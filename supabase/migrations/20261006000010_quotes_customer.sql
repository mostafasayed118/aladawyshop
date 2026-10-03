-- TASK B10-1 (2026-10-06): customer identity on the push writer —
-- supersedes 20261006000008 as the newest push_create_quote definition
-- (canonical supabase/functions/_sql/canonical/push_create_quote.sql
-- mirrors it; re-capture verbatim from live in the PM window after this
-- migration applies). NOT YET APPLIED — apply only in a PM-approved live
-- window.
--
-- Schema: additive columns on quotes
--   customer_name text NULL
--   customer_phone text NULL
-- (NULL for every pre-B10 row — history/PDF render them only when set).
--
-- Payload contract (MNT-09: new keys are OPTIONAL, always-emitted by the
-- Dart builder as null-when-absent):
--   customer_name  (optional string) and customer_phone (optional string):
--   the SAME note/delivery contract — JSON null/absent pass, non-string or
--   >280 chars -> `invalid_customer` (FINAL). Stored verbatim (no
--   trim/charset rules — same posture as delivery texts).
--
-- Validation precedence (deterministic): company_mismatch ->
-- invalid_coupon (format) -> invalid_coupon:<code> -> invalid_delivery ->
-- invalid_customer -> invalid_lines/unknown_product.
-- TS side (push_outbox_batch v15): legacy path pre-validates with the
-- same 280 cap; batch path relies on this SQL verdict — `invalid_customer`
-- added to FINAL_ROW_ERROR + CONTRACT_ROW_ERROR so a bad row parks
-- terminally instead of retry-looping as `batch_failed`.
--
-- Pull side (Dart): quotes_pull_transport._select + quote_pull_applier
-- carry the columns; the update path is ABSENT-SAFE (a page from a
-- pre-migration server row must not wipe a local value).

ALTER TABLE public.quotes
  ADD COLUMN IF NOT EXISTS customer_name text;
ALTER TABLE public.quotes
  ADD COLUMN IF NOT EXISTS customer_phone text;

CREATE OR REPLACE FUNCTION public.push_create_quote(p_company_id text, p_payload jsonb)
 RETURNS TABLE(server_id uuid, server_updated_at bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare
  v_quote quotes;
  v_line  jsonb;
  v_prod  products;
  v_retail double precision := 0;
  v_wholesale double precision := 0;
  v_unit double precision;
  v_snapshot double precision;
  v_is_wholesale boolean;
  v_code text;
  v_offer coupons;
  v_discount double precision := 0;
  v_ok text;
begin
  if coalesce(p_payload->>'company_id', '') <> p_company_id then
    raise exception 'company_mismatch' using errcode = 'P0001';
  end if;

  v_is_wholesale := (p_payload->>'tier' = 'wholesale');

  -- Coupon (optional): format first — nothing outside the sanitized
  -- token charset is ever echoed; then the company-scoped registry row
  -- (soft-deleted rows are unknown); then expiry (epoch-ms, at-or-after
  -- the instant is expired). SERVER-FIX: absent (SQL NULL) AND JSON null
  -- both pass — only a real non-string JSON value raises invalid_coupon;
  -- the string path (format + registry + expiry) runs only for strings.
  if jsonb_typeof(p_payload->'coupon') is not null
     and jsonb_typeof(p_payload->'coupon') not in ('string', 'null') then
    raise exception 'invalid_coupon' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'coupon') = 'string' then
    v_code := p_payload->>'coupon';
    if v_code !~ '^[A-Za-z0-9_-]{1,64}$' then
      raise exception 'invalid_coupon' using errcode = 'P0001';
    end if;
    select * into v_offer from coupons
     where company_id = p_company_id and code = v_code and deleted_at is null;
    if v_offer.company_id is null then
      raise exception 'invalid_coupon:%', v_code using errcode = 'P0001';
    end if;
    if v_offer.expires_at is not null
       and v_offer.expires_at < (extract(epoch from now()) * 1000)::bigint then
      raise exception 'invalid_coupon:%', v_code using errcode = 'P0001';
    end if;
  end if;

  -- Delivery texts (optional): the SAME contract as the T2a note —
  -- SERVER-FIX jsonb-null cure: absent (SQL NULL) AND JSON null both
  -- pass; only a real non-string JSON value is invalid_delivery, and the
  -- 280 cap is checked only for actual strings. Stored verbatim beyond that.
  if jsonb_typeof(p_payload->'delivery_address') is not null
     and jsonb_typeof(p_payload->'delivery_address') not in ('string', 'null') then
    raise exception 'invalid_delivery' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'delivery_address') = 'string'
     and char_length(p_payload->>'delivery_address') > 280 then
    raise exception 'invalid_delivery' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'delivery_slot') is not null
     and jsonb_typeof(p_payload->'delivery_slot') not in ('string', 'null') then
    raise exception 'invalid_delivery' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'delivery_slot') = 'string'
     and char_length(p_payload->>'delivery_slot') > 280 then
    raise exception 'invalid_delivery' using errcode = 'P0001';
  end if;

  -- B10-1 customer identity (optional): the SAME note/delivery contract —
  -- jsonb-null cure applies (absent AND JSON null both pass); a real
  -- non-string JSON value or a string over 280 chars is invalid_customer
  -- (FINAL). Stored verbatim beyond that.
  if jsonb_typeof(p_payload->'customer_name') is not null
     and jsonb_typeof(p_payload->'customer_name') not in ('string', 'null') then
    raise exception 'invalid_customer' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'customer_name') = 'string'
     and char_length(p_payload->>'customer_name') > 280 then
    raise exception 'invalid_customer' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'customer_phone') is not null
     and jsonb_typeof(p_payload->'customer_phone') not in ('string', 'null') then
    raise exception 'invalid_customer' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_payload->'customer_phone') = 'string'
     and char_length(p_payload->>'customer_phone') > 280 then
    raise exception 'invalid_customer' using errcode = 'P0001';
  end if;

  for v_line in select * from jsonb_array_elements(p_payload->'lines') loop
    if (v_line->>'qty')::int is null or (v_line->>'qty')::int <= 0 then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    -- T2a note contract (mirrors push_outbox_batch v13 validNote): the key
    -- is always emitted by the Dart builder — SERVER-FIX jsonb-null cure:
    -- absent (SQL NULL) AND JSON null both pass; only a real non-string
    -- JSON value or a string over 280 chars is invalid_lines.
    if jsonb_typeof(v_line->'note') is not null
       and jsonb_typeof(v_line->'note') not in ('string', 'null') then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    if jsonb_typeof(v_line->'note') = 'string'
       and char_length(v_line->>'note') > 280 then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    select * into v_prod from products
     where company_id = p_company_id and code = v_line->>'code';
    if v_prod.id is null then
      raise exception 'unknown_product:%', v_line->>'code' using errcode = 'P0001';
    end if;
    v_unit := (v_line->>'qty')::int::double precision;
    v_retail := v_retail + v_unit * v_prod.retail_price;
    v_wholesale := v_wholesale + v_unit * coalesce(v_prod.wholesale_price, v_prod.retail_price);
  end loop;

  -- CORE-SERVER: the discount is computed from the validated registry
  -- row, capped at the CHOSEN tier's gross — it can zero the order,
  -- never invert it, and never touches the other tier.
  if v_offer.company_id is not null then
    v_discount := least(v_offer.amount::double precision,
                        case when v_is_wholesale then v_wholesale else v_retail end);
  end if;

  -- QUOTES-PUSH (2026-10-04): owner attribution (NULL-tolerant) + BOTH
  -- computed totals (§4.6 — never zero a tier again). CORE-SERVER: +
  -- discount_code/discount_amount (server-derived; any client-stamped
  -- discount key is ignored) + delivery_address/delivery_slot verbatim
  -- (NULL for absent/null). delivery_fee is NOT payload-writable —
  -- stays DEFAULT 0 until a server-side fee schedule exists.
  -- B10-1 (2026-10-06): + customer_name/customer_phone verbatim
  -- (NULL for absent/null — pre-B10 rows stay NULL).
  insert into quotes (id, company_id, user_id, status, total_retail, total_wholesale,
                      discount_code, discount_amount, delivery_address, delivery_slot,
                      customer_name, customer_phone)
  values (
    (p_payload->>'quote_id')::uuid,
    p_company_id,
    (p_payload->>'user_id')::uuid,
    'sent',
    v_retail,
    v_wholesale,
    v_code,
    v_discount,
    p_payload->>'delivery_address',
    p_payload->>'delivery_slot',
    p_payload->>'customer_name',
    p_payload->>'customer_phone'
  )
  on conflict (id) do nothing
  returning * into v_quote;

  if v_quote.id is null then
    -- Dedup hit (resend after a lost response): answer with the original
    -- row — but ONLY when it belongs to this tenant (SEC-12).
    select * into v_quote from quotes
     where id = (p_payload->>'quote_id')::uuid and company_id = p_company_id;
    if v_quote.id is null then
      raise exception 'not_a_member' using errcode = 'P0001';
    end if;
    return query select v_quote.id, v_quote.updated_at;
    return;
  end if;

  -- COUPON-LIMITS (2026-10-03): usage enforcement — FRESH-INSERT path
  -- ONLY (the dedup/resend branch above returned before this point, so a
  -- resend never increments). One ATOMIC conditional update: the WHERE
  -- re-checks the cap under the row lock (race-safe) — a matched row
  -- increments; no row = exhausted -> invalid_coupon:<code> (same FINAL
  -- family; zero TS changes). A failed (exhausted) attempt does NOT
  -- increment — the raise rolls the whole call back, quote included; any
  -- later failure (items loop) rolls the increment back automatically —
  -- no compensation. PM residual (test phase): cancellation does NOT
  -- restore usage.
  if v_code is not null then
    update coupons set used_count = used_count + 1
     where company_id = p_company_id and code = v_code
       and (max_uses is null or used_count < max_uses)
    returning code into v_ok;
    if v_ok is null then
      raise exception 'invalid_coupon:%', v_code using errcode = 'P0001';
    end if;
  end if;

  for v_line in select * from jsonb_array_elements(p_payload->'lines') loop
    select * into v_prod from products
     where company_id = p_company_id and code = v_line->>'code';
    if v_is_wholesale then
      v_snapshot := coalesce(v_prod.wholesale_price, v_prod.retail_price);
    else
      v_snapshot := v_prod.retail_price;
    end if;
    -- T2a: the note rides per line — `->>` maps JSON null AND absent to SQL
    -- NULL, so legacy payloads persist NULL unchanged.
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot, note)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, v_snapshot, v_line->>'note');
  end loop;

  return query select v_quote.id, v_quote.updated_at;
end;
$$;

-- Keep the lockdown: service_role-only EXECUTE (20260930120000, restated by
-- 20261003000002 + 20261004000001 + 20261006000005 + 20261006000008).
revoke all on function push_create_quote(text, jsonb)
  from public, anon, authenticated;
grant execute on function push_create_quote(text, jsonb) to service_role;
