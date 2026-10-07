-- TASK NOTIF-R (2026-10-07): notifications retention/purge — daily cleanup
-- of old notification rows (same unbounded-growth threat as B8 guest PII:
-- per-user rows accumulating forever, one row per admin per event).
--
-- ADDITIVE ONLY: one SECURITY DEFINER purge function + one pg_cron schedule
-- (+ the already-installed pg_cron extension as a no-op create-if-not-exists).
-- No table/ALTER/schema change, no RLS change, no client code, no
-- edge-function change.
--
-- 2-PHASE RETENTION WINDOW (epoch-ms bigint, repo convention):
--   READ rows   (read_at IS NOT NULL): deleted after 30 days past read_at —
--               the recipient is done with them.
--   UNREAD rows (read_at IS NULL):     deleted after 90 days past created_at —
--               give the user time to see them (the 2-phase window is the
--               point of the policy).
--
-- Job name 'notifications-retention'; unschedule-first makes the schedule
-- idempotent. Scheduled at '47 3 * * *' — a DIFFERENT minute than B8's
-- '41 3 * * *' (stagger the two daily purges; B8's job is never touched).
-- Purge function is SECURITY DEFINER, execution revoked from
-- anon/authenticated/public (service_role keeps execute; cron runs it as
-- the scheduling owner).
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-07 via linked `db push`
--

create extension if not exists pg_cron;

create or replace function public.purge_expired_notifications()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.notifications
   where (read_at is not null and read_at < (extract(epoch from now()) * 1000)::bigint - (30::bigint * 86400000))
      or (read_at is null     and created_at < (extract(epoch from now()) * 1000)::bigint - (90::bigint * 86400000));
end;
$$;

revoke execute on function public.purge_expired_notifications() from anon, authenticated, public;
grant execute on function public.purge_expired_notifications() to service_role;

select cron.unschedule('notifications-retention')
where exists (select 1 from cron.job where jobname = 'notifications-retention');

select cron.schedule('notifications-retention', '47 3 * * *',
  $$select public.purge_expired_notifications()$$);
