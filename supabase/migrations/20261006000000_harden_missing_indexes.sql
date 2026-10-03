-- DB-HARDEN (2026-10-02): missing-index FLAGs from the VERIFY advisors table.
--
-- Live-introspected 2026-10-02 (SELECT-only, linked project): none of the
-- three indexes below exist; each supports an FK / policy predicate that
-- currently forces seq scans once data grows:
--   messages(sender_id)              — FK -> auth.users(id)
--                                      (20261003000006_group_chat_schema.sql:80)
--   pack_quotes(company_id)          — FK -> companies(id)
--                                      (20261005000001_ssec_pack_quotes_capture.sql:58)
--                                      + pack_quotes_admin_select qual
--   quote_items(quote_id, company_id)— composite FK quote_items_quote_company_fk
--                                      -> quotes(id, company_id)
--                                      (20260930120000_harden_push_policies.sql:24-27)
--
-- NOTE (PM grant needed to act): quote_items_company_quote_idx
-- (company_id, quote_id — 20260929000000_schema.sql:94) supports the
-- wrong column order for that composite FK. It is KEPT here (serves the
-- company-scoped reads); dropping it is a separate PM decision.
--
-- Plain CREATE INDEX (NOT concurrently) — tables are near-empty, locks trivial.
-- Idempotent: IF NOT EXISTS everywhere.
-- Down-note: drop the three indexes by name (no other object depends on them).
--
-- APPLIED LIVE (verified in schema_migrations + pg_indexes by PM
-- window 2026-10-04). Header previously claimed NOT YET APPLIED —
-- tombstone-#28 lesson, 2nd occurrence: migration headers LIE;
-- schema_migrations is ground truth.

create index if not exists messages_sender_idx
  on public.messages (sender_id);
create index if not exists pack_quotes_company_idx
  on public.pack_quotes (company_id);
create index if not exists quote_items_quote_company_idx
  on public.quote_items (quote_id, company_id);
