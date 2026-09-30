-- TASK 2 (P0): close the direct-INSERT bypass on quotes/quote_items.
--
-- A worker+ JWT could INSERT via PostgREST and skip push_create_quote
-- entirely (server-side totals/snapshot/validation). After this migration
-- the ONLY write path is edge function -> service_role -> RPC.
--
-- Verified pre-condition (2026-09-30): zero production callers write via
-- PostgREST — grep `from('quotes').insert` / `from('quote_items').insert`
-- across apps/ + packages/ returns nothing (tests are mocked). Dropping the
-- two INSERT policies therefore breaks no caller.
--
-- service_role bypasses RLS, so the RPC + Edge Function path is unaffected.
-- SELECT (members) and admin-only DELETE stay exactly as they are.
--
-- APPLY ONLY AFTER `supabase db dump`. Fresh dump 2026-09-30 BLOCKED: the
-- CLI token lacks database_write (same block as `migration list`). Rollback
-- reference = full backup 2026-09-30 OUTSIDE the repo (schema 22KB + data
-- 32KB). Policy-only DDL — no data touched; reversible by re-creating the
-- two policies from 20260929000000_schema.sql.
-- NOT YET APPLIED — needs a capable CLI token / dashboard run.

-- ── P0: no direct INSERT for any client role ───────────────────────────
-- With no INSERT policy left, default-deny closes PostgREST writes entirely.
drop policy if exists quotes_insert on quotes;
drop policy if exists quote_items_insert on quote_items;
