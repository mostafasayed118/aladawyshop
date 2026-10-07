-- TASK TIER-BRIDGE HOTFIX (2026-10-07, PM live-window catch): restore the
-- 2C-3 push_outbox producer wiring inside notify_quote_event that
-- 20261007000007 (quotes_tier) INADVERTENTLY DROPPED.
--
-- ROOT CAUSE: 00007 re-stated notify_quote_event from the 20261007000000
-- body (notifications-only). But 20261007000005 (2C-3) had since replaced
-- that function with "00000 body + push_outbox producer extension" —
-- every live quote event since 00007's apply produced a notification but
-- NO outbox row (push never claimed). Found by the PM's behavioral probe:
-- a fresh push_create_quote produced notifications but push_outbox = 0.
--
-- LESSON (binding): notify_quote_event had TWO evolutions (outbox 00005,
-- tier 00007) and NO canonical guard — a migration re-stating a function
-- must re-state its NEWEST live definition, not any older migration's.
-- Remedy in this same task: supabase/functions/_sql/canonical/
-- notify_quote_event.sql captured from live + check:sql invariants so the
-- outbox write and the tier-aware total can never be dropped again.
--
-- Body = EXACT merge: tier-aware payload (00007) + outbox-wired CTE
-- inserts with the exception-swallow posture (00005: a missed push is
-- better than a failed quote). Trigger definitions untouched (the
-- function is replaced in place; triggers still reference it).
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-07 via linked `db push`
-- (PM live window, dump-first SHA256 5DF3D46388A98FAC9E1F9144340BEAEAF926FAD85CF7EFDA894A4819FF4B089A).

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
    'total', case when new.tier = 'wholesale' then new.total_wholesale
                  when new.tier = 'retail' then new.total_retail
                  else greatest(new.total_retail, new.total_wholesale) end,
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

revoke all on function public.notify_quote_event()
  from public, anon, authenticated;
