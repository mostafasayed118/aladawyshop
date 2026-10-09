-- TASK 2C-4 (2026-10-07): FCM per-device locale — the registry column the
-- send path (send-push) reads to pick the tray-title language per DEVICE.
--
-- ADDITIVE ONLY: one new column + one named check constraint + a NEW
-- 5-arg register_fcm_token. unregister_fcm_token is UNTOUCHED. No RLS
-- change (the column rides the existing read/insert/delete policies —
-- column-level grants are not in play; the RPCs are the write surface).
--
-- Signature strategy (zero client break): the 4-arg register_fcm_token
-- is DROPPED and RECREATED as a THIN WRAPPER over the new 5-arg
-- canonical (p_locale default 'en') — old clients keep calling the same
-- 4-arg signature and get the wrapper, which registers with locale
-- 'en'; new clients (2C-4 Dart: optional locale param, device-detected)
-- call the 5-arg directly. PostgREST resolves overloads by named-arg
-- count, so both stay callable. Grant/revoke discipline is EXACTLY the
-- 2C-1 shape: revoke all from public, anon; grant execute to
-- authenticated — applied to BOTH signatures.
--
-- locale semantics: 'ar' | 'en' only (check constraint); DEFAULT 'en'
-- (unknown/null never occurs — NOT NULL), matching the send path's
-- unknown-locale → en fallback. Written on INSERT and refreshed on the
-- token upsert conflict (a device re-registering after a language
-- switch updates its locale — metadata refresh, same as user_id/
-- company_id/platform/app).
--
-- APPLIED/PENDING tombstone: APPLIED 20261007000008 — reconciled 2026-10-09.

alter table public.fcm_tokens
  add column if not exists locale text not null default 'en';

alter table public.fcm_tokens
  add constraint fcm_tokens_locale_check check (locale in ('ar', 'en'));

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

drop function public.register_fcm_token(text, text, text, text);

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
  perform public.register_fcm_token(p_token, p_company_id, p_platform, p_app, 'en');
end;
$$;

revoke all on function public.register_fcm_token(text, text, text, text, text)
  from public, anon;
revoke all on function public.register_fcm_token(text, text, text, text)
  from public, anon;
revoke all on function public.unregister_fcm_token(text)
  from public, anon;

grant execute on function public.register_fcm_token(text, text, text, text, text)
  to authenticated;
grant execute on function public.register_fcm_token(text, text, text, text)
  to authenticated;
grant execute on function public.unregister_fcm_token(text)
  to authenticated;
