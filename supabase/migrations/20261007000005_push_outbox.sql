-- TASK 2C-3 (2026-10-07): push outbox — the DB side of the push send path.
--
-- When a producer (NOTIF 2A1/2A2) writes a notifications row, a matching
-- push_outbox row is born; the send-push edge function (2C-3, PART 2)
-- claims pending rows and delivers them via FCM HTTP v1. Android devices
-- only today (2C-2 is shop-only); the send path is app-agnostic and will
-- serve pack/print/group registrations when they exist.
--
-- ADDITIVE ONLY: one new table + one partial index + RLS + one sender
-- claim RPC + CREATE OR REPLACE of the four producer trigger functions
-- (outbox fan-out added after each notifications INSERT). No drops, no
-- alters, no data backfill (fresh table, zero rows). NOT added to
-- supabase_realtime: the outbox is internal send plumbing, never UI data.
--
-- Table design (PM-ratified 2C-3):
--   notification_id  uuid NOT NULL REFERENCES notifications(id) ON DELETE
--                    CASCADE — the outbox row's lifetime is bounded by its
--                    notification; retention purge (NOTIF-R) takes the
--                    pending push with it.
--   created_at       epoch-ms bigint (repo convention: notifications:39,
--                    fcm_tokens:41).
--   sent_at          bigint NULL = pending.
--   attempts         int — send attempts made; bumped by the claim RPC.
--
-- Index: (sent_at, created_at) partial WHERE sent_at IS NULL — the
-- sender's claim query (pending rows, oldest first).
--
-- RLS posture: enabled + ZERO policies — the outbox is not a client
-- surface (service_role / SECURITY DEFINER only). Producers write as
-- definer; the sender runs as service_role; anon/authenticated see
-- nothing. (pack_quotes keeps one admin SELECT policy; the outbox needs
-- none — no client ever reads it.)
--
-- claim_push_outbox(p_limit): the sender's claim query — FOR UPDATE SKIP
-- LOCKED, limit clamped 1..100, oldest first. Each claimed row gets
-- attempts+1 AT CLAIM (the claim IS the send attempt starting); rows
-- whose bumped attempts exceed 5 are parked dead-letter (sent_at = now)
-- and NOT returned for sending. SECURITY DEFINER, execute revoked from
-- public/anon/authenticated, granted to service_role only. Disclosed
-- limit: the lock lives for the RPC call only — a row left pending after
-- a failed send can be re-claimed by a concurrent invocation (no
-- claimed_at column in the ratified schema); worst case = duplicate FCM
-- send of one notification.
--
-- Producer extension (additive, 2C-3): each notifications INSERT is
-- wrapped in a data-modifying CTE (returning id → uuid[]) so the fresh
-- row ids reach a SEPARATE BEGIN/EXCEPTION block that writes push_outbox.
-- The outbox write is log-free swallowed on ANY failure — a missed push
-- is better than a failed quote (the notification write itself is NOT
-- swallowed and keeps its existing failure semantics). The payload
-- expressions and WHERE clauses of every INSERT are byte-identical to
-- 20261007000000/20261007000002.
--
-- Route constraint: notify_chat_message addresses the conversation's
-- customer — company_id there is 'group'. Tokens registered under a
-- different app than the company the notification belongs to are the
-- 2C-3 SENDER's filter problem, not the producer's: producers just
-- outbox notification_id.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-07 via linked `db push`
-- (2C-3 WINDOW 1; dump-first protocol: pre_push_outbox_schema.sql
-- SHA256 2006ECD9E57BB13E04098A98591587D9CD1B04053EF43EF28D7B8E436019086D;
-- behavioral probes green, test rows deleted, 0 remaining)

create table if not exists public.push_outbox (
  id bigint generated always as identity primary key,
  notification_id uuid not null references public.notifications(id) on delete cascade,
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint,
  sent_at bigint,
  attempts integer not null default 0
);

create index if not exists push_outbox_pending_idx
  on public.push_outbox (sent_at, created_at)
  where sent_at is null;

alter table public.push_outbox enable row level security;

-- ZERO policies (see header): service_role/definer-only surface.

create or replace function public.claim_push_outbox(p_limit integer default 100)
 returns table (outbox_id bigint, notification_id uuid, attempts integer)
 language plpgsql
 security definer
 set search_path to 'public'
as $$
begin
  return query
  with claimed as (
    select o.id
      from public.push_outbox o
     where o.sent_at is null
     order by o.created_at, o.id
     limit least(greatest(coalesce(p_limit, 100), 1), 100)
     for update skip locked
  ),
  bumped as (
    update public.push_outbox o
       set attempts = o.attempts + 1,
           sent_at  = case when o.attempts + 1 > 5
                      then (extract(epoch from now()) * 1000)::bigint
                      else o.sent_at end
      where o.id in (select c.id from claimed c)
    returning o.id, o.notification_id, o.attempts, o.sent_at
  )
  select b.id, b.notification_id, b.attempts
    from bumped b
   where b.sent_at is null;
end;
$$;

revoke all on function public.claim_push_outbox(integer)
  from public, anon, authenticated;
grant execute on function public.claim_push_outbox(integer)
  to service_role;

-- §1 producer extension: notify_quote_event (20261007000000 body + outbox).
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
    'total', greatest(new.total_retail, new.total_wholesale)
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

-- §2 producer extension: notify_pack_quote_submitted (20261007000002 §1).
create or replace function public.notify_pack_quote_submitted()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_outbox_ids uuid[] := '{}'::uuid[];
begin
  with ins as (
    insert into public.notifications (company_id, user_id, type, payload)
    select new.company_id, uc.user_id, 'pack_quote_submitted',
           jsonb_build_object(
             'quote_id', new.id,
             'ref', new.reference,
             'customer', nullif(trim(new.first_name || ' ' || new.last_name), ''),
             'contact', new.email)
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
end;
$$;

-- §3 producer extension: notify_print_quote_submitted (20261007000002 §2).
create or replace function public.notify_print_quote_submitted()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_outbox_ids uuid[] := '{}'::uuid[];
begin
  with ins as (
    insert into public.notifications (company_id, user_id, type, payload)
    select new.company_id, uc.user_id, 'print_quote_submitted',
           jsonb_build_object(
             'quote_id', new.id,
             'ref', new.reference,
             'customer', nullif(trim(new.first_name || ' ' || new.last_name), ''),
             'contact', new.email)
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
end;
$$;

-- §4 producer extension: notify_chat_message (20261007000002 §3).
create or replace function public.notify_chat_message()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_customer_id uuid;
  v_outbox_ids uuid[] := '{}'::uuid[];
begin
  if new.sender_role not in ('staff', 'ai') then
    return new;
  end if;

  select c.customer_id into v_customer_id
    from conversations c
   where c.id = new.conversation_id;

  if v_customer_id is null then
    return new;
  end if;

  with ins as (
    insert into public.notifications (company_id, user_id, type, payload)
    values (new.company_id, v_customer_id, 'chat_message',
            jsonb_build_object(
              'conversation_id', new.conversation_id,
              'sender_name', new.sender_name,
              'sender_role', new.sender_role))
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
end;
$$;
