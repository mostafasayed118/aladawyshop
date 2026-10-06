-- TASK NOTIF (2026-10-06): in-app notification center — phase 1 (shop scope).
--
-- ADDITIVE ONLY: new table + indexes + policies + realtime publication +
-- one mark-read RPC. No drops, no alters of existing objects, no data
-- backfill (fresh table, zero rows).
--
-- Data model (owner-ratified design, PM doc 2026-10-06):
--   notifications = per-RECIPIENT rows (user_id) — read_at is personal,
--   never company-shared. Producers insert one row per admin (phase 1
--   producer: push_create_quote, separate migration).
--   Epoch-ms timestamps (bigint) — the established repo convention
--   (quotes.updated_at, coupons, pack_quotes all epoch-ms).
--
-- RLS posture (DB-HARDEN canonical shape):
--   - notifications_read: select, user_id = (select auth.uid()) —
--     initplan-wrapped (harden_initplan precedent).
--   - notifications_update_read: update — the recipient may flip read_at
--     ONLY on their own rows; with check re-asserts ownership so a row can
--     never be moved to another user. No insert/delete policies: rows are
--     born server-side (SECURITY DEFINER writers) and die by retention
--     (future: same pattern as guest_pii_retention).
--
-- Realtime: added to supabase_realtime publication — clients stream INSERT
-- + UPDATE changes (the unread count / bell badge is live).
--
-- mark_notifications_read(p_ids uuid[]): SECURITY DEFINER so the UPDATE
-- succeeds under RLS regardless of policy evaluation order; the WHERE
-- clause hard-pins user_id = auth.uid() — a user can ONLY mark their own
-- rows, even crafting a direct call with foreign ids (those ids silently
-- match nothing). Authenticated-only execute; anon/public revoked.

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  company_id text not null references public.companies(id),
  user_id uuid not null references auth.users(id),
  type text not null,
  payload jsonb not null default '{}'::jsonb,
  read_at bigint,
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index if not exists notifications_recipient_idx
  on public.notifications(company_id, user_id, created_at desc);

alter table public.notifications enable row level security;

create policy notifications_read on public.notifications
  for select using (
    user_id = (select auth.uid())
  );

create policy notifications_update_read on public.notifications
  for update
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

alter publication supabase_realtime add table public.notifications;

create or replace function public.mark_notifications_read(p_ids uuid[])
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_count integer;
begin
  update public.notifications
     set read_at = (extract(epoch from now()) * 1000)::bigint
   where id = any(p_ids)
     and user_id = (select auth.uid())
     and read_at is null;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.mark_notifications_read(uuid[])
  from public, anon;

grant execute on function public.mark_notifications_read(uuid[])
  to authenticated;
