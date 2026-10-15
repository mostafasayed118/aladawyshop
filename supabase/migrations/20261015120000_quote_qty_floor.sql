-- BL-BACKEND F1 (2026-10-15): server-side quantity floor on push_create_quote
-- (audit BL finding F1 — PM-ratified PROMPT 7B verdict contract).
--
-- WHY: the RPC accepted any line with qty > 0 (20261012090000:146-149);
-- the min/multiple floor lived client-side only (shop quote_service.dart
-- cart clamp). A crafted/desynced client could submit off-floor quantities
-- and bypass the customer-facing pricing floor entirely.
--
-- CHANGE (ONE block in the validation loop): for EVERY quote line, the
-- product's floors are READ AT WRITE TIME (products.min_qty /
-- products.qty_multiple, both not-null integer default 1,
-- 20260929000000_schema.sql:53-54 — nothing hardcoded) and a violating
-- line fails the batch with the SAME `invalid_lines` FINAL verdict the
-- function already raises for bad lines. No new token — the ratified
-- verdict contract rides the existing FINAL classification in BOTH TS
-- regexes (FINAL_ROW_ERROR + CONTRACT_ROW_ERROR, B10-1 lesson) and the
-- Dart finalRowError mirror, so zero TS/Dart churn.
--
-- FIX-SHAPE verified at source before writing:
--   - newest push_create_quote definition = THIS migration's superseded
--     body (20261012090000_quote_item_tier.sql:61-248); nothing after it
--     redefines the RPC (20261012130000 touches FCM policy/function/index
--     only). The product lookup already loads v_prod per line (:170-173),
--     so the floor rides the EXISTING loop join — no second query.
--   - the batch wrapper (push_create_quote_batch v2, 20261006000011:124)
--     dispatches through this single function per row — floors apply to
--     batch and single-op paths alike; no batch edit needed.
--   - CREATE OR REPLACE preserves the live ACL (service_role-only GRANT
--     from 20261003000005/04000001 era + ALTER SET search_path) — the
--     20261007000007/20261012090000 precedent redefines the body without
--     re-issuing grant lines.
--
-- Everything outside the added block is byte-identical to
-- 20261012090000:61-248 (all 30 canonical INVARIANT markers kept verbatim,
-- 4 new floor markers appended) — `melos run check:sql` gates this.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-15 — PM-supervised live window
-- (single-writer rule, AGENTS §6); ledger stamped 20261015120000/quote_qty_floor.

CREATE OR REPLACE FUNCTION public.push_create_quote(p_company_id text, p_payload jsonb)
 RETURNS TABLE(server_id uuid, server_updated_at bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_quote quotes;
  v_line  jsonb;
  v_prod  products;
  v_retail double precision := 0;
  v_wholesale double precision := 0;
  v_unit double precision;
  v_snapshot double precision;
  v_line_tier text;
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
    if jsonb_typeof(v_line->'note') is not null
       and jsonb_typeof(v_line->'note') not in ('string', 'null') then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    if jsonb_typeof(v_line->'note') = 'string'
       and char_length(v_line->>'note') > 280 then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    -- E4-PERLINE (2026-10-12): per-line tier — the SAME jsonb-null cure
    -- as note: absent AND JSON null both pass (legacy payloads keep
    -- working); a non-string JSON value or a string outside
    -- ('retail','wholesale') is invalid_lines (FINAL).
    if jsonb_typeof(v_line->'tier') is not null
       and jsonb_typeof(v_line->'tier') not in ('string', 'null') then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    if v_line->>'tier' is not null
       and v_line->>'tier' not in ('retail', 'wholesale') then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    select * into v_prod from products
     where company_id = p_company_id and code = v_line->>'code';
    if v_prod.id is null then
      raise exception 'unknown_product:%', v_line->>'code' using errcode = 'P0001';
    end if;
    -- BL-BACKEND F1 (2026-10-15): server-side quantity floor — the client
    -- cart clamp is advisory only; the server enforces the product's own
    -- floors READ AT WRITE TIME (never hardcoded). A line below the
    -- product's minimum, or not a multiple of its pack multiple, fails
    -- with the SAME `invalid_lines` FINAL verdict this function already
    -- raises for bad lines (no new token, zero TS/Dart churn).
    if (v_line->>'qty')::int < v_prod.min_qty
       or (v_prod.qty_multiple > 1
           and (v_line->>'qty')::int % v_prod.qty_multiple <> 0) then
      raise exception 'invalid_lines' using errcode = 'P0001';
    end if;
    v_unit := (v_line->>'qty')::int::double precision;
    v_retail := v_retail + v_unit * v_prod.retail_price;
    v_wholesale := v_wholesale + v_unit * coalesce(v_prod.wholesale_price, v_prod.retail_price);
  end loop;

  if v_offer.company_id is not null then
    v_discount := least(v_offer.amount::double precision,
                        case when v_is_wholesale then v_wholesale else v_retail end);
  end if;

  insert into quotes (id, company_id, user_id, status, total_retail, total_wholesale,
                      discount_code, discount_amount, delivery_address, delivery_slot,
                      customer_name, customer_phone,
                      tier)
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
    p_payload->>'customer_phone',
    case when v_is_wholesale then 'wholesale' else 'retail' end
  )
  on conflict (id) do nothing
  returning * into v_quote;

  if v_quote.id is null then
    select * into v_quote from quotes
     where id = (p_payload->>'quote_id')::uuid and company_id = p_company_id;
    if v_quote.id is null then
      raise exception 'not_a_member' using errcode = 'P0001';
    end if;
    return query select v_quote.id, v_quote.updated_at;
    return;
  end if;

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
    -- E4-PERLINE (2026-10-12): the LINE's resolved tier decides the
    -- snapshot — a stamped line keeps its tier (wholesale still falls
    -- back to retail per-row when the product carries no wholesale
    -- price, the old quote-level branch's exact posture); an unstamped
    -- line rides the quote-level default (v_is_wholesale). The stored
    -- tier is the RESOLVED concrete value, never null on this path.
    v_line_tier := coalesce(v_line->>'tier', case when v_is_wholesale then 'wholesale' else 'retail' end);
    v_snapshot := coalesce(v_prod.wholesale_price, v_prod.retail_price);
    if v_line_tier = 'retail' then
      v_snapshot := v_prod.retail_price;
    end if;
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot, tier, note)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, v_snapshot, v_line_tier, v_line->>'note');
  end loop;

  return query select v_quote.id, v_quote.updated_at;
end;
$function$;
