-- TASK G4a (2026-10-01) — group chat schema: accounts + roles groundwork,
-- conversations/messages with airtight RLS + realtime publication.
-- Same conventions as 20260929000000_schema.sql: company_id everywhere,
-- epoch-ms bigint timestamps, updated_at via public.set_updated_at(),
-- user_companies is the ONLY membership source (multitenancy.md §4).
--
-- ═════════════════════════════════════════════════════════════════════════════
-- LEGAL STATUS TRANSITION MATRIX
-- (enforced by conversations_guard_update; applies to every writer except
--  service_role — the G4b edge-function path. Customers have NO update policy
--  at all, so in practice every guarded writer is 'group' staff via RLS.)
--
--   FROM \ TO | open | queued | active | closed | unchanged
--   ----------+------+--------+--------+--------+-----------
--   open      |  —   |   Y    |   Y    |   Y    |     Y
--   queued    |  Y   |   —    |   Y    |   Y    |     Y      (claim = queued→active)
--   active    |  N   |   Y    |   —    |   Y    |     Y      (re-queue = active→queued)
--   closed    |  N   |   N    |   N    |   —    |     Y
--
--   closed is TERMINAL for every client path: reopen ONLY via service_role
--   (later action). active→open is illegal (must re-queue or close first).
--
--   Additionally, for non-service_role writers:
--   - company_id / customer_id: immutable (identity columns)
--   - mode: immutable — ai↔human handoff flows ONLY through the G4b
--     edge function (service_role)
--   - assigned_to: settable to yourself (claim) or NULL (unclaim) only —
--     staff can never assign a conversation to somebody else
-- ═════════════════════════════════════════════════════════════════════════════

-- ─────────────────────────────────────────────────────────────────────────────
-- Seed: tenant 'group' — replay-safe (on conflict do nothing; same shape as
-- the 'pack' tenant seed in 20261003000004).
-- ─────────────────────────────────────────────────────────────────────────────

insert into public.companies (id, name, slug)
values ('group', 'Adawy Group', 'group')
on conflict (id) do nothing;

-- ─────────────────────────────────────────────────────────────────────────────
-- conversations — one row per customer thread (AI-first, human handoff later).
-- Writes: NO insert policy (conversations are created by the G4b edge
-- function with service_role — pack_quotes intentional pattern), NO delete
-- policy; UPDATE = staff only (policy below), state legality = guard trigger.
-- ─────────────────────────────────────────────────────────────────────────────

create table public.conversations (
  id                    uuid primary key default gen_random_uuid(),
  company_id            text not null default 'group' references public.companies(id),
  customer_id           uuid not null references auth.users(id),
  status                text not null default 'open'
                        check (status in ('open','queued','active','closed')),
  mode                  text not null default 'ai' check (mode in ('ai','human')),
  assigned_to           uuid references auth.users(id),
  staff_last_read_at    bigint,
  customer_last_read_at bigint,
  last_message_at       bigint,
  created_at            bigint not null default (extract(epoch from now()) * 1000)::bigint,
  updated_at            bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index conversations_customer_idx on public.conversations(customer_id);
create index conversations_company_status_idx on public.conversations(company_id, status);
create index conversations_assigned_idx on public.conversations(assigned_to);

create trigger conversations_set_updated_at before update on public.conversations
  for each row execute function public.set_updated_at();

-- ─────────────────────────────────────────────────────────────────────────────
-- messages — append-only chat log. sender_id NULL = ai/system (name is
-- server-provided). client_message_id = client idempotency key (unique when
-- present, so a resend can never duplicate a row).
-- Writes: NO insert policy except staff (below), NO delete policy.
-- ─────────────────────────────────────────────────────────────────────────────

create table public.messages (
  id                uuid primary key default gen_random_uuid(),
  conversation_id   uuid not null references public.conversations(id) on delete cascade,
  company_id        text not null default 'group',
  sender_id         uuid references auth.users(id),   -- NULL = ai/system
  sender_role       text not null
                    check (sender_role in ('customer','staff','ai','system')),
  sender_name       text not null default '',
  body              text not null check (char_length(body) between 1 and 4000),
  client_message_id uuid,
  created_at        bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index messages_conversation_created_idx
  on public.messages(conversation_id, created_at);
create unique index messages_client_message_id_uniq
  on public.messages(client_message_id) where client_message_id is not null;

-- BEFORE INSERT: staff/customer rows carry the display name from auth.users
-- (raw_user_meta_data.display_name set at signup). NULL sender_id rows
-- (ai/system) keep the server-provided name untouched.
-- SECURITY DEFINER only to read auth.users without a policy of its own;
-- execute is revoked from every API role — it is reachable ONLY as a trigger
-- in the table-owner context (repo pattern: rl_hit grants shape).
create or replace function public.messages_fill_sender_name() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.sender_id is not null then
    select coalesce(
             u.raw_user_meta_data ->> 'display_name',
             u.raw_user_meta_data ->> 'name',
             split_part(u.email, '@', 1),
             ''
           )
      into new.sender_name
      from auth.users u
      where u.id = new.sender_id;
  end if;
  return new;
end;
$$;

revoke all on function public.messages_fill_sender_name() from public;
revoke all on function public.messages_fill_sender_name() from anon;
revoke all on function public.messages_fill_sender_name() from authenticated;
revoke all on function public.messages_fill_sender_name() from service_role;

create trigger messages_fill_sender_name before insert on public.messages
  for each row execute function public.messages_fill_sender_name();

-- ─────────────────────────────────────────────────────────────────────────────
-- Guard trigger on conversations UPDATE — the transition matrix from the file
-- header, as code. service_role (G4b edge function) is exempt; every other
-- writer is bound by the matrix + the immutability/claim rules.
-- ─────────────────────────────────────────────────────────────────────────────

create or replace function public.conversations_guard_update() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.role() = 'service_role' then
    return new;
  end if;

  -- Identity columns are frozen outside the service_role path.
  if new.company_id is distinct from old.company_id
     or new.customer_id is distinct from old.customer_id then
    raise exception using
      message = 'conversations.company_id/customer_id are immutable',
      errcode = 'check_violation';
  end if;

  -- mode is owned by the handoff pipeline (G4b edge function).
  if new.mode is distinct from old.mode then
    raise exception using
      message = 'conversations.mode changes flow through the handoff edge function',
      errcode = 'check_violation';
  end if;

  -- Claim/unclaim only: staff may point assigned_to at themselves or clear it.
  if new.assigned_to is not null
     and new.assigned_to is distinct from old.assigned_to
     and (auth.uid() is null or new.assigned_to <> auth.uid()) then
    raise exception using
      message = 'conversations.assigned_to may only be set to yourself',
      errcode = 'check_violation';
  end if;

  -- Status matrix (header comment is the spec; this is the enforcement).
  if new.status is distinct from old.status then
    if not exists (
      select 1
      where (old.status, new.status) in (
        ('open','queued'),  ('open','active'),  ('open','closed'),
        ('queued','open'),  ('queued','active'),('queued','closed'),
        ('active','queued'),('active','closed')
      )
    ) then
      raise exception using
        message = 'illegal status transition ' || old.status || ' -> ' || new.status,
        errcode = 'check_violation';
    end if;
  end if;

  return new;
end;
$$;

create trigger conversations_guard_update before update on public.conversations
  for each row execute function public.conversations_guard_update();

-- ─────────────────────────────────────────────────────────────────────────────
-- RLS — read split from write; user_companies is the ONLY membership source.
-- Staff predicate (spec verbatim): a user_companies row (user_id=auth.uid(),
-- company_id='group', role in ('admin','manager')) AND (status='queued' OR
-- assigned_to=auth.uid() OR that row's role='admin').
-- ─────────────────────────────────────────────────────────────────────────────

alter table public.conversations enable row level security;

-- Read: the customer who owns the thread, plus staff per the predicate above
-- (managers see queued or own threads; admins see everything in 'group').
create policy conversations_read on public.conversations
  for select using (
    customer_id = auth.uid()
    or exists (
      select 1 from public.user_companies uc
      where uc.user_id = auth.uid()
        and uc.company_id = 'group'
        and uc.role in ('admin','manager')
        and (
          status = 'queued'
          or assigned_to = auth.uid()
          or uc.role = 'admin'
        )
    )
  );

-- Write: staff only, same predicate for using + with check (state legality is
-- the guard trigger's job). Customers get NO update policy.
create policy conversations_staff_update on public.conversations
  for update using (
    exists (
      select 1 from public.user_companies uc
      where uc.user_id = auth.uid()
        and uc.company_id = 'group'
        and uc.role in ('admin','manager')
        and (
          status = 'queued'
          or assigned_to = auth.uid()
          or uc.role = 'admin'
        )
    )
  ) with check (
    exists (
      select 1 from public.user_companies uc
      where uc.user_id = auth.uid()
        and uc.company_id = 'group'
        and uc.role in ('admin','manager')
        and (
          status = 'queued'
          or assigned_to = auth.uid()
          or uc.role = 'admin'
        )
    )
  );

-- NO conversations INSERT policy (created via edge function/service_role in
-- G4b — pack_quotes intentional pattern). NO delete policies.

alter table public.messages enable row level security;

-- Read: any conversation visible under the conversations predicate.
create policy messages_read on public.messages
  for select using (
    exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (
          c.customer_id = auth.uid()
          or exists (
            select 1 from public.user_companies uc
            where uc.user_id = auth.uid()
              and uc.company_id = 'group'
              and uc.role in ('admin','manager')
              and (
                c.status = 'queued'
                or c.assigned_to = auth.uid()
                or uc.role = 'admin'
              )
          )
        )
    )
  );

-- Write: staff only — the sender is the caller, the thread is claimed by them
-- and in human mode. NO customer/ai/system insert policies (ai/system rows are
-- written by the G4b edge function with service_role; customers never write
-- messages over REST — G4b ships the customer path).
create policy messages_staff_insert on public.messages
  for insert with check (
    sender_id = auth.uid()
    and sender_role = 'staff'
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and c.assigned_to = auth.uid()
        and c.mode = 'human'
    )
  );

-- NO delete policies.

-- ─────────────────────────────────────────────────────────────────────────────
-- Realtime: both tables in supabase_realtime — replay-safe membership guard
-- (a re-push must never error or duplicate).
-- ─────────────────────────────────────────────────────────────────────────────

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'conversations'
  ) then
    alter publication supabase_realtime add table public.conversations;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
end
$$;
