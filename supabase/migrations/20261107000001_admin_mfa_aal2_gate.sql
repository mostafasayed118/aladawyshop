-- MFA-GATE (2026-11-07) — require aal2 on the ADMIN quote read policy.
--
-- STATUS: **PENDING — DO NOT `db push` BEFORE THE RUNBOOK STEPS 1-2**
-- (docs/mfa-runbook.md). This migration is safe-by-construction: it only
-- starts enforcing aal2 for a user who ALREADY has a verified factor, so it
-- can never lock out an account that has not enrolled yet. Applying it early
-- is a no-op; applying it after enrollment closes the aal1 hole.
--
-- WHY: the 2026-11-06 audit's only go-live blocker. The app's 4-layer gate
-- (password -> OTP -> pattern -> biometric) is device-privacy; the server
-- authenticates the PASSWORD GRANT ONLY, so a stolen password + a direct
-- GoTrue call reads every admin quote with `aal1`. Genuine 2FA is Supabase
-- MFA (TOTP): after the challenge the JWT carries `aal: 'aal2'`, and this
-- policy is where that claim becomes an authorization decision.
--
-- ROLLOUT (safe two-step):
--   1. enable TOTP MFA in the project (dashboard -> Authentication -> MFA);
--   2. every (pack|print|group) ADMIN enrolls via the new client surface
--      (`SupabaseMfaApi.mfaEnroll` + `mfaChallenge` + `mfaVerify`);
--   3. apply this migration (no-op for un-enrolled accounts, so no lockout);
--   4. probe behaviour: admin aal2 -> rows, admin aal1 WITH a verified factor
--      -> 0 rows, anon -> 0, non-admin -> 0.
--
-- REVERT: drop the policy and recreate the previous definition
-- (`company_id in (select company_id from user_companies where user_id =
-- auth.uid() and role = 'admin')`) — the previous body is preserved below in
-- a comment so the revert is copy-paste.

-- ── 1. helpers ────────────────────────────────────────────────────────────────

-- True when THIS request's JWT is aal2. `auth.jwt()` is NULL for anon, so the
-- coalesce keeps the expression NULL-safe (a NULL in a policy is a deny).
create or replace function public.jwt_aal2()
returns boolean
language sql
stable
set search_path = ''
as $fn$
  select coalesce((select auth.jwt()) ->> 'aal' = 'aal2', false);
$fn$;

revoke all on function public.jwt_aal2() from public;
grant execute on function public.jwt_aal2() to authenticated, service_role;

-- True when the signed-in user has at least one VERIFIED factor. SECURITY
-- DEFINER because `auth.mfa_factors` is not readable through RLS by clients;
-- the function body is fully qualified and the search_path is empty (the
-- rl_hit lesson).
create or replace function public.has_verified_mfa()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from auth.mfa_factors f
    where f.user_id = (select auth.uid())
      and f.status = 'verified'
  );
$fn$;

revoke all on function public.has_verified_mfa() from public;
grant execute on function public.has_verified_mfa() to authenticated, service_role;

-- ── 2. the admin policies (LIVE defs from 20261006000002 / 20261006000012;
--        this file restates them verbatim and ADDS the aal2 clause) ─────────

-- Previous body (for the revert):
--   using (
--     company_id in (
--       select uc.company_id
--       from user_companies uc
--       where uc.user_id = (select auth.uid()) and uc.role = 'admin'
--     )
--   )

drop policy if exists pack_quotes_admin_select on public.pack_quotes;
create policy pack_quotes_admin_select on public.pack_quotes
  for select
  using (
    company_id in (
      select uc.company_id
      from user_companies uc
      where uc.user_id = (select auth.uid()) and uc.role = 'admin'
    )
    and (public.jwt_aal2() or not public.has_verified_mfa())
  );

-- print_quotes admin read (same shape; the print console reads PostgREST with
-- the admin's own JWT, see print_admin_auth.dart).
drop policy if exists print_quotes_admin_select on public.print_quotes;
create policy print_quotes_admin_select on public.print_quotes
  for select
  using (
    company_id in (
      select uc.company_id
      from user_companies uc
      where uc.user_id = (select auth.uid()) and uc.role = 'admin'
    )
    and (public.jwt_aal2() or not public.has_verified_mfa())
  );

-- APPLIED / PENDING tombstone (updated at apply time by the PM window):
--   PENDING as of 2026-11-07 — waiting on runbook steps 1-2 (project MFA
--   enabled + every admin enrolled). Applying before that is still safe
--   (no-op), it just enforces nothing.
