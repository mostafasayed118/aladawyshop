-- TASK 2C-1 (2026-10-07): FCM device token registry — the server-side
-- table + register/unregister RPCs that the push layer (2C-3) reads.
-- NO sending here (2C-3), no client code (2C-2), no Firebase config.
--
-- ADDITIVE ONLY: one new table + one index + RLS + two SECURITY DEFINER
-- RPCs. No drops, no alters, no data backfill (fresh table, zero rows).
-- NOT added to supabase_realtime: tokens are not UI data — never
-- streamed to clients.
--
-- Design rationale (owner-ratified):
--   token text PRIMARY KEY — the FCM registration token is globally
--   unique and IS the identity of the device install; re-registering
--   the same token is an UPSERT (metadata refresh), never a duplicate.
--   Rows are IMMUTABLE from the client: no UPDATE policy — re-register
--   = upsert via the RPC, unregister = delete via the RPC (minimal
--   surface). user_id is re-asserted SERVER-SIDE inside both RPCs —
--   a client can never register/unregister a token for someone else.
--   Epoch-ms bigint timestamps — the established repo convention
--   (notifications.created_at:39, quotes.updated_at, pack_quotes).
--
-- RLS posture (DB-HARDEN canonical shape, initplan-wrapped):
--   fcm_tokens_read         — select using  user_id = (select auth.uid())
--   fcm_tokens_write_insert — insert with check user_id = (select auth.uid())
--   fcm_tokens_write_delete — delete using  user_id = (select auth.uid())
--   NO update policy (tokens are immutable). Direct writes outside the
--   RPCs are still scoped to the caller's own rows.
--
-- register_fcm_token / unregister_fcm_token: SECURITY DEFINER so the
-- write succeeds under RLS; the WHERE/values hard-pin user_id =
-- (select auth.uid()) — a crafted call can only ever touch the
-- caller's own rows. Authenticated-only execute; anon/public revoked.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-07 via linked `db push`

create table if not exists public.fcm_tokens (
  token text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  company_id text not null references public.companies(id),
  platform text not null check (platform in ('android', 'ios')),
  app text not null check (app in ('shop', 'pack', 'print', 'group')),
  created_at bigint not null default (extract(epoch from now()) * 1000)::bigint,
  updated_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index if not exists fcm_tokens_user_idx
  on public.fcm_tokens(user_id, company_id);

alter table public.fcm_tokens enable row level security;

create policy fcm_tokens_read on public.fcm_tokens
  for select using (
    user_id = (select auth.uid())
  );

create policy fcm_tokens_write_insert on public.fcm_tokens
  for insert
  with check (user_id = (select auth.uid()));

create policy fcm_tokens_write_delete on public.fcm_tokens
  for delete
  using (user_id = (select auth.uid()));

create or replace function public.register_fcm_token(
  p_token text,
  p_company_id text,
  p_platform text,
  p_app text
)
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $$
begin
  insert into public.fcm_tokens (
    token, user_id, company_id, platform, app, created_at, updated_at
  ) values (
    p_token,
    (select auth.uid()),
    p_company_id,
    p_platform,
    p_app,
    (extract(epoch from now()) * 1000)::bigint,
    (extract(epoch from now()) * 1000)::bigint
  )
  on conflict (token) do update
    set user_id    = (select auth.uid()),
        company_id = p_company_id,
        platform   = p_platform,
        app        = p_app,
        updated_at = (extract(epoch from now()) * 1000)::bigint;
end;
$$;

create or replace function public.unregister_fcm_token(p_token text)
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $$
begin
  delete from public.fcm_tokens
   where token = p_token
     and user_id = (select auth.uid());
end;
$$;

revoke all on function public.register_fcm_token(text, text, text, text)
  from public, anon;
revoke all on function public.unregister_fcm_token(text)
  from public, anon;

grant execute on function public.register_fcm_token(text, text, text, text)
  to authenticated;
grant execute on function public.unregister_fcm_token(text)
  to authenticated;
