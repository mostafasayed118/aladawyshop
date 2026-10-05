-- B8 guest PII retention (audit 2026-10-05, owner-approved window 2026-10-05).
-- Daily hard-DELETE of guest-submitted quote/contact rows older than 180 days.
-- Scope (audit G4 named the guest-PII surfaces):
--   pack_quotes            created_at BIGINT epoch millis (quote_pull_applier.dart:195)
--   print_quotes           created_at BIGINT epoch millis (mirror of pack capture)
--   pack_contact_messages  created_at TIMESTAMPTZ
-- No FK children reference these tables (information_schema verified in-window).
-- Job name 'guest-pii-retention'; unschedule-first makes the schedule idempotent.
-- purge function is SECURITY DEFINER, execution revoked from anon/authenticated
-- (service_role keeps execute; cron runs it as the scheduling owner).

create extension if not exists pg_cron;

create or replace function public.purge_expired_guest_pii()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.pack_quotes
   where created_at < (extract(epoch from now()) * 1000)::bigint - (180::bigint * 86400000);
  delete from public.print_quotes
   where created_at < (extract(epoch from now()) * 1000)::bigint - (180::bigint * 86400000);
  delete from public.pack_contact_messages
   where created_at < now() - interval '180 days';
end;
$$;

revoke execute on function public.purge_expired_guest_pii() from anon, authenticated, public;
grant execute on function public.purge_expired_guest_pii() to service_role;

select cron.unschedule('guest-pii-retention')
where exists (select 1 from cron.job where jobname = 'guest-pii-retention');

select cron.schedule('guest-pii-retention', '41 3 * * *',
  $$select public.purge_expired_guest_pii()$$);
