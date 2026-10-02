-- TASK CORE-SERVER (2026-10-06): delivery fields + quote status lifecycle,
-- additive only.
--
-- 1. quotes.delivery_address / delivery_slot (nullable TEXT): the push
--    payload carries them per QUOTE (not per line); absent/JSON-null
--    keeps NULL — legacy payloads persist unchanged (MNT-09 optional
--    keys). Same text posture as the T2a note: stored verbatim, length
--    capped at 280 by the writer (push_create_quote + push_outbox_batch
--    v14 `invalid_delivery`), no charset/trim transformation.
-- 2. quotes.delivery_fee NUMERIC NOT NULL DEFAULT 0: column reserved for
--    a future server-side fee schedule. The push payload does NOT carry
--    it — client-stamped money is not accepted (the same reason totals
--    are computed from products, not echoed). Stays 0 until a fee
--    source exists.
-- 3. Status lifecycle extension — ADDITIVE via NOT VALID: the initial
--    schema deliberately left `status` free-text ('draft' | 'sent',
--    "lifecycle grows later"). This migration adds the check NOW, with
--    the three new order statuses ('confirmed', 'ordered', 'cancelled')
--    the shop badge mapping already displays (PM fix 2026-10-06: the
--    SHOP-CLIENT display switch maps 'ordered' — the CHECK must accept
--    it, otherwise a future server write of 'ordered' would 500).
--    NOT VALID = existing rows are NOT re-validated (untouched —
--    a live row outside this set, if any ever existed, would not block
--    the migration); every NEW/updated row is enforced immediately.
--    `validate constraint` (re-checking old rows) is a separate PM
--    live-DB decision, never assumed here.

alter table quotes
  add column if not exists delivery_address text,
  add column if not exists delivery_slot text,
  add column if not exists delivery_fee numeric not null default 0;

alter table quotes
  add constraint quotes_status_check
  check (status in ('draft', 'sent', 'confirmed', 'ordered', 'cancelled'))
  not valid;

-- Covering index: order-status screens ("this company's confirmed /
-- ordered / cancelled orders") filter company+status together — mirrors the
-- products_company_updated_idx shape.
create index if not exists quotes_company_status_idx
  on quotes(company_id, status);
