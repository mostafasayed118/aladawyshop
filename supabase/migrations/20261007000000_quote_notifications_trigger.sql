-- TASK NOTIF 2A1 (2026-10-06): shop quote notification producers — the
-- server-side writer for public.notifications (20261006072437, which is
-- live and EMPTY: phase 1 shipped the table + UI, no producer yet).
--
-- ADDITIVE ONLY: one SECURITY DEFINER trigger function + two triggers on
-- quotes. No ALTER of quotes, no new RLS policies (the function writes as
-- definer; reads are already covered by notifications_read), no publication
-- change (notifications is already a supabase_realtime member), no backfill
-- (fresh table, zero rows).
--
-- Design (owner-ratified NOTIF 2A1): per-RECIPIENT rows — read_at is
-- personal, never company-shared.
--   1. quote_submitted — AFTER INSERT on quotes when status <> 'draft'
--      (the fresh-insert path of push_create_quote writes 'sent'; draft
--      rows produce nothing): one row per company admin
--      (user_companies role = 'admin').
--   2. quote_status — AFTER UPDATE OF status when it actually changed:
--      one row for the quote owner (quotes.user_id; SKIPPED when NULL —
--      guest quotes have no recipient) + one row per company admin.
--
-- Payload keys match what the shop tile reads
-- (notifications_page.dart: quote_id/ref/customer/total):
--   quote_id = quotes.id (deep link to the receipt)
--   ref      = quotes.id::text — ground truth: quotes has NO ref/number
--              column; the shop's "reference id" IS the quote id
--              (quote_receipt_body.dart round-9, quotes_history_cards.dart
--              long-press copy). Nothing invented.
--   customer = quotes.customer_name (nullable — the tile skips it)
--   total    = greatest(total_retail, total_wholesale). Legacy rows carry
--              the chosen tier as the ONLY non-zero total (AGENTS.md §6
--              known deviation), so greatest = the displayed total.
--              Post-4.6 rows (20261006000008) carry BOTH gross tiers and
--              the tier itself is not stored; products enforce
--              wholesale_price <= retail_price, so greatest reports the
--              retail gross — an upper bound, never understated. A tier
--              column is future work if the exact tier number is needed.
--   status / prev = NEW.status / OLD.status (quote_status only).
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-06 via linked `db push`
-- (NOTIF 2A1 live window; dump-first protocol, behavioral probes green,
-- test rows deleted, 0 remaining).

create or replace function public.notify_quote_event()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_payload jsonb;
begin
  v_payload := jsonb_build_object(
    'quote_id', new.id,
    'ref', new.id::text,
    'customer', new.customer_name,
    'total', greatest(new.total_retail, new.total_wholesale)
  );

  if (tg_op = 'INSERT') then
    -- §1 quote_submitted: one row per company admin. The WHEN clause on
    -- the trigger already excludes draft inserts.
    insert into public.notifications (company_id, user_id, type, payload)
    select new.company_id, uc.user_id, 'quote_submitted',
           v_payload || jsonb_build_object('status', new.status)
      from user_companies uc
     where uc.company_id = new.company_id
       and uc.role = 'admin';
    return new;
  elsif (tg_op = 'UPDATE') then
    -- §2 recipient A: the quote owner — skipped entirely for guest quotes
    -- (user_id IS NULL has no recipient row to address).
    if new.user_id is not null then
      insert into public.notifications (company_id, user_id, type, payload)
      values (new.company_id, new.user_id, 'quote_status',
              v_payload || jsonb_build_object(
                'status', new.status, 'prev', old.status));
    end if;
    -- §2 recipient set B: the company admins (same roster as §1).
    insert into public.notifications (company_id, user_id, type, payload)
    select new.company_id, uc.user_id, 'quote_status',
           v_payload || jsonb_build_object(
             'status', new.status, 'prev', old.status)
      from user_companies uc
     where uc.company_id = new.company_id
       and uc.role = 'admin';
    return new;
  end if;
  return new;
end;
$$;

-- Hardening (20261006000004 convention): the trigger function is not an
-- RPC surface — revoke it from every direct-call path so PostgREST never
-- exposes it; trigger invocation does not need EXECUTE privileges.
revoke all on function public.notify_quote_event()
  from public, anon, authenticated;

create trigger quotes_notify_submitted
  after insert on public.quotes
  for each row
  when (new.status <> 'draft')
  execute function public.notify_quote_event();

create trigger quotes_notify_status
  after update of status on public.quotes
  for each row
  when (old.status is distinct from new.status)
  execute function public.notify_quote_event();
