-- BL-BACKEND F6 (2026-10-15): the B8 retention purge now covers shop's
-- customer PII on quotes (audit BL finding F6).
--
-- WHY: the guest-PII purge (20261005120000_guest_pii_retention.sql:14-28,
-- its sole definition — nothing after it reshaped it) covers pack_quotes/
-- print_quotes/pack_contact_messages ONLY. Shop's customer-identifying
-- columns landed 2026-10-06 and were never added, so expired rows keep
-- guest/customer identity forever:
--   quotes.customer_name + customer_phone (20261006000010:31-34, B10-1)
--   quotes.delivery_address + delivery_slot (20261006000007:29-30)
--
-- PURGED COLUMNS (the ONLY columns touched — ANONYMIZED to NULL on
-- expired rows; the quote rows themselves STAY: they are business records
-- the owner's history/PDF still read, and quotes.id is the client's
-- idempotency key):
--   1. public.quotes.customer_name
--   2. public.quotes.customer_phone
--   3. public.quotes.delivery_address
--   4. public.quotes.delivery_slot
--
-- Retention math: the EXACT B8 180-day epoch-millis window, untouched
-- ((extract(epoch from now()) * 1000)::bigint - (180::bigint * 86400000));
-- quotes.created_at is epoch-millis bigint (20260929000000_schema.sql:74).
-- Idempotent: the WHERE also requires at least one PII column set, so an
-- already-cleaned row is never rewritten again.
--
-- DELIBERATE side effect: the existing quotes_set_updated_at trigger
-- (20260929000000_schema.sql:110) stamps updated_at on the anonymized
-- rows — pull clients then re-fetch and drop their LOCAL PII copy too
-- (silently skipping the stamp would leave every device carrying the
-- PII forever; the pull applier is additive-column ABSENT-SAFE, so a
-- null re-read overwrites correctly).
--
-- ADDITIVE ONLY: the function body gains ONE guarded UPDATE — the three
-- B8 deletes stay byte-identical. The 'guest-pii-retention' pg_cron
-- schedule ('41 3 * * *', 20261005120000:36-37) is UNTOUCHED: cron calls
-- this function by name and picks up the extended body on its next run;
-- no re-schedule (re-scheduling is how a window could drift). revoke/
-- grant restated verbatim as an idempotent ACL guard (CREATE OR REPLACE
-- preserves ACLs; B8 posture kept).
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-15 — PM-supervised live window
-- (single-writer rule, AGENTS §6); ledger stamped 20261015120002/quotes_pii_purge.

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
  -- BL-BACKEND F6: shop customer PII — SAME 180-day grace window,
  -- anonymize-only (rows stay; only identity columns NULL).
  update public.quotes
     set customer_name = null,
         customer_phone = null,
         delivery_address = null,
         delivery_slot = null
   where created_at < (extract(epoch from now()) * 1000)::bigint - (180::bigint * 86400000)
     and (customer_name is not null
          or customer_phone is not null
          or delivery_address is not null
          or delivery_slot is not null);
end;
$$;

revoke execute on function public.purge_expired_guest_pii() from anon, authenticated, public;
grant execute on function public.purge_expired_guest_pii() to service_role;
