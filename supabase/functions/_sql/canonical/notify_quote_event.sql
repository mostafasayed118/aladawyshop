-- canonical — migrations must keep these invariants.
-- Source: pg_get_functiondef('public.notify_quote_event()'::regprocedure),
-- captured verbatim from live 2026-10-07 after
-- 20261007000009_notify_quote_event_outbox_restore.sql applied (PM live
-- window). This canonical gate EXISTS because of a real incident the same
-- day: 20261007000007 (quotes_tier) re-stated this function from the OLD
-- 20261007000000 body and silently DROPPED the 2C-3 push_outbox producer
-- extension (20261007000005) — quote notifications kept being born but no
-- push was ever queued. Found by the PM's behavioral probe (fresh quote →
-- notifications 1, push_outbox 0). Lesson: a migration re-stating a
-- function must re-state its NEWEST live definition, and a function with
-- multiple evolutions needs this canonical file.
--
-- E4-PERLINE (2026-10-12): 'total' becomes the per-quote PAYABLE —
-- sum(price_snapshot * qty) over this quote's items, the exact payable
-- for legacy AND mixed carts (per-line tier, 20261012090000, PENDING at
-- capture time; the PM live window applies it and a post-apply verbatim
-- re-capture follows) — with the existing tier-aware case as the
-- coalesce fallback (tier-NULL legacy rows keep the old bounds
-- behavior). The 'tier' payload key is UNCHANGED.
--
-- This file is REFERENCE ONLY — never applied by `db push` (it lives
-- outside supabase/migrations/). `melos run check:sql`
-- (scripts/check_function_drift.ps1) fails any migration whose NEWEST
-- definition of this function drops an INVARIANT marker listed at the
-- bottom.

create or replace function public.notify_quote_event()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_payload jsonb;
  v_outbox_ids uuid[] := '{}'::uuid[];
begin
  v_payload := jsonb_build_object(
    'quote_id', new.id,
    'ref', new.id::text,
    'customer', new.customer_name,
    'total', coalesce((select sum(price_snapshot * qty) from quote_items where quote_id = new.id),
                      case when new.tier = 'wholesale' then new.total_wholesale
                           when new.tier = 'retail' then new.total_retail
                           else greatest(new.total_retail, new.total_wholesale) end),
    'tier', new.tier
  );

  if (tg_op = 'INSERT') then
    -- §1 quote_submitted: one row per company admin. The WHEN clause on
    -- the trigger already excludes draft inserts.
    with ins as (
      insert into public.notifications (company_id, user_id, type, payload)
      select new.company_id, uc.user_id, 'quote_submitted',
             v_payload || jsonb_build_object('status', new.status)
        from user_companies uc
       where uc.company_id = new.company_id
         and uc.role = 'admin'
      returning id
    )
    select coalesce(array_agg(id), '{}'::uuid[]) into v_outbox_ids from ins;
    begin
      insert into public.push_outbox (notification_id)
      select unnest(v_outbox_ids);
    exception when others then
      null; -- 2C-3: a missed push is better than a failed quote (log-free)
    end;
    return new;
  elsif (tg_op = 'UPDATE') then
    -- §2 recipient A: the quote owner — skipped entirely for guest quotes
    -- (user_id IS NULL has no recipient row to address).
    if new.user_id is not null then
      with ins as (
        insert into public.notifications (company_id, user_id, type, payload)
        values (new.company_id, new.user_id, 'quote_status',
                v_payload || jsonb_build_object(
                  'status', new.status, 'prev', old.status))
        returning id
      )
      select coalesce(array_agg(id), '{}'::uuid[]) into v_outbox_ids from ins;
      begin
        insert into public.push_outbox (notification_id)
        select unnest(v_outbox_ids);
      exception when others then
        null; -- 2C-3: a missed push is better than a failed quote (log-free)
      end;
    end if;
    -- §2 recipient set B: the company admins (same roster as §1).
    with ins as (
      insert into public.notifications (company_id, user_id, type, payload)
      select new.company_id, uc.user_id, 'quote_status',
             v_payload || jsonb_build_object(
               'status', new.status, 'prev', old.status)
        from user_companies uc
       where uc.company_id = new.company_id
         and uc.role = 'admin'
      returning id
    )
    select coalesce(array_agg(id), '{}'::uuid[]) into v_outbox_ids from ins;
    begin
      insert into public.push_outbox (notification_id)
      select unnest(v_outbox_ids);
    exception when others then
      null; -- 2C-3: a missed push is better than a failed quote (log-free)
    end;
    return new;
  end if;
  return new;
end;
$$;

-- INVARIANTS (substring, case-insensitive — must appear in the NEWEST
-- migration definition of this function):
-- the outbox producer write MUST survive every restatement (the 2C-3
-- push chain depends on it — the incident this gate was born from):
-- INVARIANT: insert into public.push_outbox (notification_id)
-- the exception-swallow posture (a missed push beats a failed quote):
-- INVARIANT: exception when others then
-- the notification identity/shape contract:
-- INVARIANT: 'ref', new.id::text
-- INVARIANT: quote_submitted
-- INVARIANT: quote_status
-- TIER-BRIDGE (2026-10-07) — the exact chosen-tier total with the
-- legacy greatest() fallback (tier-NULL rows behave as before):
-- INVARIANT: case when new.tier = 'wholesale' then new.total_wholesale
-- INVARIANT: greatest(new.total_retail, new.total_wholesale)
-- E4-PERLINE (2026-10-12) — the notification total is the per-quote
-- payable (exact for legacy AND mixed carts), tier-aware case kept as
-- the coalesce fallback:
-- INVARIANT: sum(price_snapshot * qty) from quote_items where quote_id = new.id
