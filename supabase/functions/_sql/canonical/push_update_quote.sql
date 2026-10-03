-- canonical — migrations must keep these invariants.
-- Source: pg_get_functiondef('public.push_update_quote(text,jsonb)'::regprocedure),
-- introduced by TASK B11-6 (migration 20261006000011, 2026-10-06).
-- This file is REFERENCE ONLY — never applied by `db push` (it lives outside
-- supabase/migrations/). `melos run check:sql` (scripts/check_function_drift.ps1)
-- fails any migration whose NEWEST definition of this function drops an
-- INVARIANT marker listed at the bottom.
--
-- TASK B11-6: quote-level EDIT for the shop app — customer_name /
-- customer_phone / delivery_address / delivery_slot ONLY. Lines, totals and
-- the coupon are NOT writable on update (the money stays frozen; line edits
-- are the reorder flow's job). Editability: status='sent' AND
-- discount_code is null, re-checked inside ONE conditional UPDATE's WHERE
-- (race-safe vs a concurrent lifecycle flip); every miss — unknown quote,
-- wrong company, progressed status, couponed quote — collapses to the ONE
-- FINAL verdict `quote_not_editable` (no state leaked). Malformed quote_id
-- is guarded to `invalid_row` BEFORE the ::uuid cast (a raw cast error
-- would sanitize to `batch_failed` = retryable = retry loop).
--
-- CONTRACT: the four text keys keep the exact create-path contract —
-- jsonb-null cure (ABSENT and JSON null BOTH pass, writing SQL NULL via
-- `->>'k'`), non-string JSON value or string > 280 chars →
-- invalid_delivery / invalid_customer (FINAL, same tokens as create).
-- IDEMPOTENCY: no dedupe row — the update writes ABSOLUTE values, so a
-- resend re-applies to the same result; if the quote progressed meanwhile
-- the resend answers quote_not_editable (FINAL) — same shape as the
-- original answer would have been.

CREATE OR REPLACE FUNCTION public.push_update_quote(p_company_id text, p_payload jsonb)
 RETURNS TABLE(server_id uuid, server_updated_at bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_quote quotes;
begin
  if coalesce(p_payload->>'company_id', '') <> p_company_id then
    raise exception 'company_mismatch' using errcode = 'P0001';
  end if;

  if coalesce(p_payload->>'quote_id', '')
     !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    raise exception 'invalid_row' using errcode = 'P0001';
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

  update quotes set
    delivery_address = p_payload->>'delivery_address',
    delivery_slot    = p_payload->>'delivery_slot',
    customer_name    = p_payload->>'customer_name',
    customer_phone   = p_payload->>'customer_phone'
  where id = (p_payload->>'quote_id')::uuid
    and company_id = p_company_id
    and status = 'sent'
    and discount_code is null
  returning * into v_quote;

  if v_quote.id is null then
    raise exception 'quote_not_editable' using errcode = 'P0001';
  end if;

  return query select v_quote.id, v_quote.updated_at;
end;
$function$;

-- INVARIANTS (substring, case-insensitive — must appear in the NEWEST
-- migration definition of this function):
-- INVARIANT: and company_id = p_company_id
-- INVARIANT: and status = 'sent'
-- INVARIANT: and discount_code is null
-- INVARIANT: quote_not_editable
-- INVARIANT: company_mismatch
-- INVARIANT: invalid_delivery
-- INVARIANT: invalid_customer
-- INVARIANT: jsonb_typeof
