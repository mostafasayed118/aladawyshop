-- TASK PUSH-INVOKER (2026-10-07): per-minute push invoker — pg_cron + pg_net
-- + Vault drive the send-push edge function every minute.
--
-- OBJECTIVE: push delivery latency collapses from "whenever any client
-- invokes" to ≤60s worst case. A pg_cron job fires this SECURITY DEFINER
-- wrapper every minute; the wrapper reads the service_role key FROM VAULT
-- (NEVER hardcoded — cron.job's command column is plain-text visible to
-- anyone who can read cron.job) and issues ONE async pg_net http_post to
-- the deployed send-push function. The send-push function itself is
-- UNTOUCHED (its claim/send/mark flow is proven E2E in 2C-3).
--
-- Design:
--   1. create extension pg_net (0.20.4, was not installed) → net schema.
--   2. public.invoke_send_push(): SECURITY DEFINER, search_path pinned to
--      public. Reads the key via
--      (select decrypted_secret from vault.decrypted_secrets
--        where name = 'service_role_key'); NULL → return (fail-quiet;
--      the manual/client invoke path still exists — same log-free swallow
--      posture as the 2C-3 outbox producer writes). Then ONE
--      net.http_post (async, returns request id) with the Bearer header.
--   3. Grant posture mirrors the retention functions
--      (20261005120000/20261007000003): execute revoked from
--      anon/authenticated/public, granted to service_role. The cron job
--      runs as postgres (both existing jobs: username='postgres') which
--      is the function OWNER — owners always execute.
--   4. cron.schedule AFTER unschedule-if-exists ('send-push-invoker'),
--      '* * * * *' (every minute). The 2 existing jobs (guest-pii-retention
--      41 3, notifications-retention 47 3) are untouched — no stagger
--      needed for an every-minute job.
--
-- Secret hygiene: the vault secret VALUE is set in-window via a transient
-- SQL call (Management API query endpoint, in-process variable only) — it
-- appears in NO migration file, NO cron command, NO report. This file
-- references the secret by NAME only.
--
-- ADDITIVE ONLY: one extension + one function + one cron job. No drops,
-- no alters, no table changes.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-07 via linked `db push`
-- (PUSH-INVOKER live window; dump-first protocol:
-- pre_push_invoker_schema.sql SHA256
-- 4B47C3C8CDCBDF7680E91CDF1B4E853F9C7D5BE014958B6FA23A42E0ED5CF6CF,
-- 67484 bytes; behavioral probe green, test rows deleted, 0 remaining).

create extension if not exists pg_net;

create or replace function public.invoke_send_push()
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_key text;
begin
  select decrypted_secret into v_key
    from vault.decrypted_secrets
   where name = 'service_role_key'
   limit 1;

  if v_key is null then
    return; -- fail-quiet: manual/client invoke path still exists
  end if;

  perform net.http_post(
    url     := 'https://luypziuvhstbqdrfdqkl.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
                 'Authorization', 'Bearer ' || v_key,
                 'Content-Type', 'application/json'),
    body    := '{}'::jsonb);
end;
$$;

revoke execute on function public.invoke_send_push()
  from anon, authenticated, public;
grant execute on function public.invoke_send_push()
  to service_role;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'send-push-invoker') then
    perform cron.unschedule('send-push-invoker');
  end if;
end $$;

select cron.schedule('send-push-invoker', '* * * * *',
  $$select public.invoke_send_push()$$);
