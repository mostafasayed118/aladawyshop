-- Adawy monorepo — pull RPC for the products scope (sync-design.md §5)
--
-- WHY THIS EXISTS
-- The app's PullTransport GETs `{scope, since, company_id, limit, offset}` and
-- applyProductRecords expects each row to carry `server_id` + `server_updated_at`.
-- Plain Supabase REST returns `id` / `updated_at` instead, so without this
-- rename every row would be skipped by the mapper (server_updated_at == null).
--
-- ─────────────────────────────────────────────────────────────────────────────
-- WHY THE CURSOR IS A COMPOSITE (updated_at, id) — not updated_at alone
-- ─────────────────────────────────────────────────────────────────────────────
-- The seeded shelf has ALL 53 rows sharing ONE updated_at (they arrived in a
-- single migration), and any future bulk update re-creates the same situation.
-- PullEngine advances its cursor to the page MAX and re-queries with an
-- EXCLUSIVE lower bound, stopping on the first empty page. With a non-unique
-- sort key that sequence drops every row tied with the cursor:
--
--     page 1 (since=0, limit=20) -> 20 rows, cursor := T
--     page 2 (since=T)           -> 0 rows  ("updated_at > T" excludes the ties)
--     engine stops at 20/53 — 33 rows silently lost.
--
-- Verified against the live data before/after: since-only = 20/53,
-- composite keyset = 53/53 with zero duplicates.
--
-- The engine is used unchanged: it sends `since` as an int and always offset 0.
-- `p_since_id` is the SECOND half of the cursor, carried as an OPAQUE string.
-- On a first pull the app sends p_since_id = '' (the empty string sorts before
-- every uuid text, so the predicate matches from the very beginning).
-- ─────────────────────────────────────────────────────────────────────────────
--
-- CONTRACT (must match packages/adawy_core/lib/src/sync/sync_pull.dart):
--   * p_since / p_since_id — exclusive composite lower bound (the cursor).
--   * p_limit / p_offset   — the engine always sends offset 0 (T11 §10 fix);
--                            the params exist so the signature matches.
--   * ORDER BY (updated_at, id) ASC — the cursor is the page MAX, so the window
--                            must be scanned oldest-first, ties broken by id.
--
-- SECURITY: SECURITY INVOKER (explicit here). The caller's JWT is honoured and
-- the `products_read` RLS policy still applies, so this function CANNOT widen
-- access: a user with no user_companies row still gets zero rows. Never switch
-- to SECURITY DEFINER — that would bypass RLS and break multi-tenancy.
--
-- RETURN TYPES mirror the table 1:1 (double precision, not integer — the
-- columns are `double precision`; a mismatched RETURNS TABLE fails to create).
create or replace function get_products_for_company(
  p_company_id text,
  p_since       bigint  default 0,
  p_limit       integer default 500,
  p_offset      integer default 0,
  p_since_id    text    default ''
)
returns table (
  server_id         uuid,
  server_updated_at bigint,
  deleted_at        bigint,
  code              text,
  name_ar           text,
  name_en           text,
  category          text,
  description       text,
  retail_price      double precision,
  wholesale_price   double precision,
  unit              text,
  min_qty           integer,
  qty_multiple      integer,
  best_seller       boolean,
  is_new            boolean,
  image_path        text,
  source_url        text,
  company_id        text
)
language sql
stable
security invoker
set search_path = public
as $$
  select
    p.id                as server_id,
    p.updated_at        as server_updated_at,
    p.deleted_at        as deleted_at,
    p.code              as code,
    p.name_ar           as name_ar,
    p.name_en           as name_en,
    p.category          as category,
    p.description       as description,
    p.retail_price      as retail_price,
    p.wholesale_price   as wholesale_price,
    p.unit              as unit,
    p.min_qty           as min_qty,
    p.qty_multiple      as qty_multiple,
    p.best_seller       as best_seller,
    p.is_new            as is_new,
    p.image_path        as image_path,
    p.source_url        as source_url,
    p.company_id        as company_id
  from products p
  where p.company_id = p_company_id
    -- Composite keyset: strictly greater on the tuple, so rows tied with the
    -- cursor timestamp are still delivered (broken only by id).
    and (p.updated_at, p.id::text) > (p_since, p_since_id)
  order by p.updated_at asc, p.id asc
  limit p_limit
  offset p_offset;
$$;

comment on function get_products_for_company(text, bigint, integer, integer, text) is
  'Pull scope "products" for one tenant. Renames id->server_id and updated_at->server_updated_at to match the app sync contract. Pages on the composite keyset (updated_at, id) because updated_at is NOT unique (all 53 seeded rows share one timestamp) — a since-only cursor silently drops every tied row. SECURITY INVOKER so products_read RLS still gates the rows.';
