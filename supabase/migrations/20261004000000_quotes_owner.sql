-- TASK QUOTES-SCHEMA (2026-10-01, PM-fixed contract): owner identity on
-- quotes + a personal read policy — WITHOUT changing today's reads.
--
-- quotes (20260929000000_schema.sql:67-76) has NO owner column: reads are
-- company-wide through quotes_read. This migration is purely ADDITIVE:
--   1. quotes.user_id (uuid NULL) — owner identity.
--   2. quotes_owner_read — for select using user_id = auth.uid(), added
--      ALONGSIDE the existing policies; nothing dropped or rewritten.
--
-- Attribution semantics:
--   user_id IS NULL = legacy pre-attribution row — stays ownerless and
--     company-visible exactly as today (NULL never matches this policy,
--     so quotes_read remains the only gate for those rows). NO backfill:
--     history is attributed to whoever wrote it, never assigned a fake
--     owner.
--   user_id = caller's uid — the owner additionally matches
--     quotes_owner_read (quotes_read still applies; permissive OR).
--
-- Writes unchanged: no INSERT/UPDATE/DELETE policy added — writes stay
-- service_role-only through the push edge function -> RPC path
-- (20261002000000 closed the direct-INSERT bypass; service_role bypasses
-- RLS, so the RPC path is unaffected).

alter table public.quotes
  add column user_id uuid null;

comment on column public.quotes.user_id is
  'Owner identity; NULL = legacy pre-attribution row (company-visible as before). No backfill.';

create policy quotes_owner_read on public.quotes
  for select
  using (user_id = auth.uid());
