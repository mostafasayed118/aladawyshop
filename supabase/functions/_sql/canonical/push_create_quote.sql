-- canonical — migrations must keep these invariants.
-- Source: pg_get_functiondef('public.push_create_quote(text,jsonb)'::regprocedure),
-- captured verbatim from live 2026-09-30 (TASK 18b/19; def_md5
-- ba14c36e39ee1493badd0e51cbc9ac69), then evolved by TASK QUOTES-PUSH
-- (2026-10-04): + quotes.user_id owner attribution (NULL-tolerant —
-- payloads without user_id keep working) and BOTH computed totals written
-- (§4.6 — the tier case-zeroing is deleted; never zero a tier again),
-- then evolved by T2a (2026-10-06): + per-line note — quote_items.note
-- (20261006000005) with the SAME note contract as the TS validator
-- (push_outbox_batch v13 validNote: string ≤280 else invalid_lines),
-- then evolved by CORE-SERVER (2026-10-06): + coupon + delivery —
-- quotes.discount_code/discount_amount (server-derived from the
-- company-scoped `coupons` registry, capped at the chosen tier's gross;
-- totals stay GROSS), quotes.delivery_address/delivery_slot (note
-- contract: string ≤280 else invalid_delivery), delivery_fee NOT
-- payload-writable (no fee schedule yet; stays DEFAULT 0). Coupon
-- verdicts: malformed -> bare `invalid_coupon`; unknown/expired ->
-- `invalid_coupon:<code>` — both FINAL TS-side with the token sanitized
-- to [A-Za-z0-9_-]{1,64} (push_outbox_batch v14).
-- SERVER-FIX (2026-10-06): jsonb-null cure mirrored from (20261006000008) —
-- jsonb null != SQL NULL (`'{"a":null}'::jsonb -> 'a' IS NOT NULL` is TRUE,
-- its jsonb_typeof is 'null'), so the previous `->'k' is not null and
-- jsonb_typeof(...) <> 'string'` guards RAISED on explicit JSON nulls
-- (the Dart builder ALWAYS emits `note`, null when empty — MNT-09 — so
-- every no-note quote submit failed under live 20261006000005). Cure:
-- raise only when `jsonb_typeof(v) IS NOT NULL AND jsonb_typeof(v) NOT IN
-- ('string','null')`; the >280 cap is checked ONLY when the value is a
-- string. JSON null and absent BOTH pass, matching the TS layer.
-- COUPON-LIMITS (2026-10-03): + usage limits — coupons.max_uses (NULL =
-- unlimited) / used_count (20261006000006) enforced on the FRESH-INSERT
-- path ONLY, atomically, by one conditional update — the usage-limit line:
--   update coupons set used_count = used_count + 1
--    where ... and (max_uses is null or used_count < max_uses)
--    returning code into v_ok
-- (the WHERE re-check runs under the row lock — race-safe); no row =
-- exhausted -> `invalid_coupon:<code>` (same FINAL family, zero TS
-- changes — already a FINAL row verdict in the TS FINAL_ROW_ERROR
-- regex). The dedup/resend branch returns the ORIGINAL row BEFORE the
-- increment — resends never consume a use; failed attempts never
-- increment (the raise rolls the call back). PM residual (test phase):
-- cancellation does NOT restore usage. Mirrors (20261006000008).
-- (20261006000008). Re-capture verbatim from live in the PM window after
-- the migration applies.
-- TIER-BRIDGE (2026-10-07): re-captured VERBATIM from live after
-- 20261007000007_quotes_tier.sql applied (PM live window, dump-first
-- SHA256 5DF3D46388A98FAC9E1F9144340BEAEAF926FAD85CF7EFDA894A4819FF4B089A):
-- + quotes.tier (nullable text check in ('retail','wholesale')) written
-- on the fresh-insert path from the already-computed v_is_wholesale —
-- notify_quote_event (20261007000007) then reports the EXACT chosen-tier
-- total in the notification payload (greatest() fallback stays for
-- tier-NULL legacy rows). Payload contract UNCHANGED (no new verdicts;
-- 'tier' other than 'wholesale' still = retail).
-- TASK B10-1 (2026-10-06): + customer identity — quotes.customer_name/
-- customer_phone (20261006000010, supersedes 20261006000008): SAME
-- note/delivery contract (string ≤280 else `invalid_customer`, FINAL;
-- jsonb-null cure applies — JSON null and absent both pass), stored
-- verbatim. TS v15: legacy path pre-validates, batch path relies on the
-- SQL verdict (`invalid_customer` added to FINAL_ROW_ERROR +
-- CONTRACT_ROW_ERROR so it parks terminally, never retries as
-- batch_failed). Dart pull (transport select + applier) carries the
-- columns; the update path is ABSENT-SAFE. Mirrors 20261006000010.
-- E4-PERLINE (2026-10-12): + per-line tier — quote_items.tier
-- (20261012090000, PENDING at capture time; the PM live window applies
-- it and a post-apply verbatim re-capture follows): line-loop tier
-- validation (the SAME jsonb-null cure as note — absent AND JSON null
-- pass; non-string or off-enum -> `invalid_lines` FINAL), the items
-- snapshot resolves the LINE's tier first (coalesce(v_line->>'tier',
-- quote default); wholesale still falls back to retail per-row when the
-- product carries no wholesale price), and the items INSERT gains the
-- tier column storing the RESOLVED concrete value. Quote-level tier
-- stays as-payload (the submit default). No new verdict tokens;
-- `invalid_lines` is already FINAL in both TS regexes.
-- BL-BACKEND F1 (2026-10-15): + server-side quantity floor (PENDING —
-- the PM live window applies 20261015120000 and re-captures): inside the
-- validation loop's existing per-line product lookup, a line below the
-- product's min_qty, or not a multiple of its qty_multiple, raises the
-- SAME `invalid_lines` FINAL verdict (no new token, zero TS/Dart churn).
-- Floors are read from products.min_qty/qty_multiple at write time
-- (never hardcoded); the batch wrapper dispatches per row through this
-- function, so batch and single-op share the floor.
-- This file is REFERENCE ONLY — never applied by `db push` (it lives outside
-- supabase/migrations/). `melos run check:sql` (scripts/check_function_drift.ps1)
-- fails any migration whose NEWEST definition of this function drops an
-- INVARIANT marker listed at the bottom.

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
$function$

-- INVARIANTS (substring, case-insensitive — must appear in the NEWEST
-- migration definition of this function):
-- INVARIANT: v_snapshot := coalesce(v_prod.wholesale_price
-- INVARIANT: on conflict (id) do nothing
-- INVARIANT: and company_id = p_company_id
-- QUOTES-PUSH (2026-10-04) — these two catch the regressions this task fixed:
-- owner attribution must stay in the insert:
-- INVARIANT: (p_payload->>'user_id')::uuid
-- plain computed totals (a reintroduced `case ... else v_retail end` zeroing
-- would no longer contain this exact substring):
-- INVARIANT: v_retail,
-- T2a (2026-10-06) — the note must stay persisted per line:
-- INVARIANT: v_line->>'note');
-- CORE-SERVER (2026-10-06) — coupon + delivery contract:
-- registry lookup must stay company-scoped + soft-delete-aware:
-- INVARIANT: from coupons
-- INVARIANT: and deleted_at is null
-- the registry verdict echoes the pre-sanitized token:
-- INVARIANT: invalid_coupon:%
-- malformed (bare token, nothing echoed) and delivery text cap:
-- INVARIANT: invalid_coupon
-- INVARIANT: invalid_delivery
-- discount is SERVER-derived, capped at the chosen tier's gross:
-- INVARIANT: least(v_offer.amount
-- and it is PERSISTED as its own column (totals stay gross):
-- INVARIANT: discount_amount
-- INVARIANT: delivery_slot
-- COUPON-LIMITS (2026-10-03) — usage enforcement is fresh-path-only and
-- atomic (the dedup/resend branch returns BEFORE the increment):
-- INVARIANT: if v_code is not null then
-- INVARIANT: set used_count = used_count + 1
-- INVARIANT: and (max_uses is null or used_count < max_uses)
-- INVARIANT: returning code into v_ok
-- B10-1 (2026-10-06) — customer identity contract:
-- INVARIANT: invalid_customer
-- INVARIANT: customer_name
-- INVARIANT: customer_phone
-- TIER-BRIDGE (2026-10-07) — the chosen tier must stay persisted on the
-- fresh-insert path (the notification's exact-total source):
-- INVARIANT: case when v_is_wholesale then 'wholesale' else 'retail' end
-- E4-PERLINE (2026-10-12) — per-line tier snapshot + concrete insert:
-- INVARIANT: v_line->>'tier' not in ('retail', 'wholesale')
-- INVARIANT: v_line_tier := coalesce(v_line->>'tier', case when v_is_wholesale then 'wholesale' else 'retail' end)
-- INVARIANT: if v_line_tier = 'retail' then
-- INVARIANT: price_snapshot, tier, note)
-- INVARIANT: v_line_tier, v_line->>'note');
-- BL-BACKEND F1 (2026-10-15) — the server-side floor must stay (read at
-- write time from the product row; verdict stays the FINAL invalid_lines):
-- INVARIANT: (v_line->>'qty')::int < v_prod.min_qty
-- INVARIANT: or (v_prod.qty_multiple > 1
-- INVARIANT: (v_line->>'qty')::int % v_prod.qty_multiple <> 0
-- INVARIANT: raise exception 'invalid_lines' using errcode = 'P0001'
