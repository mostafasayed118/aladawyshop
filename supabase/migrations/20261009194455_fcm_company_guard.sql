-- SUPABASE-SEC (2026-10-09): register_fcm_token requires user_companies
-- membership. The RPC is SECURITY DEFINER (by design — it writes
-- fcm_tokens on behalf of the caller), which means ANY authenticated user
-- could previously register a token under ANY company_id and start
-- receiving (or polluting) that company's push fan-out. This migration
-- adds a membership guard BEFORE the insert: the caller must have a
-- user_companies row for p_company_id, else the RPC fails with
-- 'company_not_member' (errcode P0001) and nothing is written.
--
-- Definition is byte-for-byte the LIVE 5-arg canonical (verified via
-- pg_get_functiondef before writing) PLUS the guard. SECURITY DEFINER +
-- SET search_path kept exactly. The 4-arg wrapper delegates to this
-- function, so both call paths are guarded. Grants are untouched —
-- CREATE OR REPLACE preserves the existing ACL (revoke public/anon,
-- grant authenticated, per 20261007000008).
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-09 via linked `db push`.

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
        updated_at = (extract(epoch from now()) * 1000)::bigint;
end;
$$;
