-- TASK CORE-SERVER (2026-10-06): coupon discounts on quotes — registry +
-- quote columns, additive only.
--
-- 1. `coupons` — the company-scoped registry the push RPC validates
--    against (push_outbox_batch v14: unknown/expired -> per-row FINAL
--    `invalid_coupon:<code>`; the code token itself is restricted to
--    [A-Za-z0-9_-]{1,64} TS-side AND regex-checked SQL-side).
--    multitenancy.md golden rule: company_id NOT NULL, company-leading
--    index (the composite PK (company_id, code) IS the mandatory lookup
--    index — one index serves both the golden rule and the RPC lookup).
--    RLS on, READ policy mirrors products_read (members of the company);
--    NO write policies — coupons are managed via migrations/dashboard
--    only (service_role), the same server-curated posture as products.
--    Soft delete via deleted_at (sync-design §5); the RPC ignores
--    deleted rows. NO seed rows: an empty registry fails closed — every
--    coupon is "unknown" until the PM seeds real ones.
-- 2. quotes.discount_code / discount_amount: the APPLIED coupon on a
--    quote. Both NULL-tolerant/0-default — legacy quotes (and legacy
--    payloads, MNT-09 optional-keys rule) keep working untouched.
--    total_retail/total_wholesale stay GROSS (canonical invariant — never
--    zeroed, never discount-subtracted); the net = gross - discount.
-- 3. Covering index: admin/coupon-report lookups "quotes of this company
--    that used code X" — partial, only discounted rows.

-- ── coupons registry ──────────────────────────────────────────────────────
create table if not exists coupons (
  company_id  text not null references companies(id),
  code        text not null check (code ~ '^[A-Za-z0-9_-]{1,64}$'),
  amount      numeric not null check (amount > 0),
  expires_at  bigint,             -- epoch-ms, NULL = never expires
  deleted_at  bigint,             -- epoch-ms, NULL = alive (sync-design §5)
  created_at  bigint not null default (extract(epoch from now()) * 1000)::bigint,
  updated_at  bigint not null default (extract(epoch from now()) * 1000)::bigint,
  primary key (company_id, code)
);
-- company-leading index = multitenancy.md §3 mandatory index (PK prefix).
-- Code charset is enforced at the table too: only sanitized tokens can
-- ever become registry rows, so RPC errors echoing a code are pre-safe.

alter table coupons enable row level security;
-- SERVER-FIX (2026-10-06): auth.uid() wrapped as (select auth.uid()) — the
-- DB-HARDEN initplan pattern (20261006000002) — evaluated ONCE per statement
-- instead of per row; pre-empts the advisor initplan WARN. Semantics identical.
create policy coupons_read on coupons
  for select using (
    company_id in (select company_id from user_companies where user_id = (select auth.uid()))
  );

create trigger coupons_set_updated_at before update on coupons
  for each row execute function set_updated_at();

-- ── quotes: applied discount ──────────────────────────────────────────────
alter table quotes
  add column if not exists discount_code text,
  add column if not exists discount_amount numeric not null default 0;

-- Covering/partial: report + admin reads of discounted quotes per company.
create index if not exists quotes_company_discount_idx
  on quotes(company_id, discount_code) where discount_code is not null;
