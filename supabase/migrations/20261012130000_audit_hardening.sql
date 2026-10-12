-- AUDIT-FIX (2026-10-12, owner-approved backend window): three additive
-- hardenings from the 6-agent audit reconciliation (all probe-verified at
-- source 2026-10-12 before writing).
--
-- Live pre-state (verified read-only in-window):
--   fcm_tokens_write_insert = user-only WITH CHECK (the cross-tenant hole);
--   register_fcm_token 5-arg live body == repo 20261009194455 (verified via
--   pg_get_functiondef 2026-10-12, byte-identical modulo formatting);
--   notifications carries ONLY the company-leading recipient index.
-- Dump-first: pre_schema.sql 73760B SHA256
-- FA8A3B4AB4FAA002EC6E7449C53BD3FAC9C896A5C83F14008ED394D072C3F5F4
-- (outside the repo, never commit).
--
-- Rollback (per statement, git-referenced):
--   (1) drop policy fcm_tokens_write_insert ...; recreate the user-only
--       version from 20261007000004_fcm_tokens.sql:55-57;
--   (2) restate register_fcm_token from 20261009194455 (drop the WHERE);
--   (3) drop index if exists notifications_user_created_idx.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-12 via MCP apply_migration
-- (backend window; dump-first FA8A3B4A, MCP stamp 20261012095615 repaired
-- to this repo version; all 3 statements + the stamp repair verified live).

-- (1) FCM REST INSERT: the caller must hold a user_companies row for the
-- company they register under (audit #1: any authenticated user could POST
-- any company_id and pollute that tenant's push fan-out). Anon callers
-- (auth.uid() NULL) fail closed: NULL is never IN the member set.
drop policy if exists fcm_tokens_write_insert on public.fcm_tokens;
create policy fcm_tokens_write_insert on public.fcm_tokens
  for insert
  with check (
    user_id = (select auth.uid())
    and company_id in (
      select company_id from public.user_companies
      where user_id = (select auth.uid())
    )
  );

-- (2) register_fcm_token upsert: a token row owned by another user in the
-- same tenant must NOT be reassigned (audit #2). The WHERE on DO UPDATE
-- makes a foreign-token conflict a silent no-op (no existence oracle,
-- chat-send precedent) while the owner's own refresh path is unchanged.
-- Body = the LIVE 5-arg definition PLUS the WHERE. CREATE OR REPLACE
-- preserves the ACL (revoke public/anon, grant authenticated, per
-- 20261007000008 + 20261009194455).
create or replace function public.register_fcm_token(
  p_token text,
  p_company_id text,
  p_platform text,
  p_app text,
  p_locale text default 'en'
)
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $$
begin
  if not exists (
    select 1 from public.user_companies uc
    where uc.user_id = auth.uid()
      and uc.company_id = p_company_id
  ) then
    raise exception 'company_not_member' using errcode = 'P0001';
  end if;

  insert into public.fcm_tokens (
    token, user_id, company_id, platform, app, locale,
    created_at, updated_at
  ) values (
    p_token,
    (select auth.uid()),
    p_company_id,
    p_platform,
    p_app,
    p_locale,
    (extract(epoch from now()) * 1000)::bigint,
    (extract(epoch from now()) * 1000)::bigint
  )
  on conflict (token) do update
    set user_id    = (select auth.uid()),
        company_id = p_company_id,
        platform   = p_platform,
        app        = p_app,
        locale     = p_locale,
        updated_at = (extract(epoch from now()) * 1000)::bigint
    where fcm_tokens.user_id = (select auth.uid());
end;
$$;

-- (3) notifications user-leading index (audit #3): every access path
-- filters user_id alone (RLS policies, notifications_transport, realtime
-- socket); the company-leading recipient index cannot serve them
-- (Postgres has no btree skip-scan). Pure addition; the old index stays
-- for company-scoped admin reads.
create index if not exists notifications_user_created_idx
  on public.notifications (user_id, created_at desc);
