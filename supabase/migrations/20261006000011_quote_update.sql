-- TASK B11-6 (2026-10-06): update_quote — quote-level EDIT for the shop app.
--
-- SCOPE (PM-approved, v1): the receipt page's edit sheet rewrites the
-- QUOTE-LEVEL identity fields ONLY — customer_name / customer_phone /
-- delivery_address / delivery_slot. Lines, totals and the coupon are NOT
-- writable on update: the server leaves quote_items + the money columns
-- untouched (the discount cap math stays frozen; line edits are covered by
-- the existing reorder flow and join a later task if ever needed).
--
-- EDITABILITY RULE: an update is accepted ONLY while
--     status = 'sent'  AND  discount_code is null
-- (one conditional UPDATE's WHERE — race-safe against a concurrent
-- confirm/ordered/cancel flip). Anything else — unknown quote, wrong
-- company, progressed lifecycle, couponed (frozen) quote — collapses to
-- ONE verdict: `quote_not_editable` (no state leaked, no token zoo).
-- The verdict is FINAL on the client (outbox row parks; the UI blocked
-- the edit path already — this is the server's backstop).
--
-- CONTRACT (mirrors push_create_quote evolution): the four text keys keep
-- the exact note/delivery contract — jsonb-null cure applies (ABSENT and
-- JSON null BOTH pass and write SQL NULL), a real non-string JSON value
-- or a string over 280 chars raises invalid_delivery / invalid_customer
-- (same FINAL tokens as create). `->>'k'` maps JSON null to SQL NULL, so
-- the write side needs no special casing.
--
-- IDEMPOTENCY: no dedupe table — the update writes ABSOLUTE values, so a
-- resent row re-applies to the same result (safe). If the quote progressed
-- between the lost response and the resend, the resend answers
-- quote_not_editable — FINAL, same as the first answer would have been.
--
-- BATCH DISPATCH: push_create_quote_batch goes v2 — per row, the payload's
-- `type` picks the writer ('create_quote' → the frozen create writer,
-- 'update_quote' → this editor, anything else → per-row verdict
-- `unsupported_type`). Legacy payloads (type always present since v10)
-- behave exactly as before; per-row autonomy + sqlerrm passthrough are
-- unchanged (the TS sanitizer gains the two new tokens in v16).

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

  -- A malformed quote_id would die in the ::uuid cast with a raw Postgres
  -- message (→ `batch_failed`, retryable → retry loop). Guard it to the
  -- FINAL `invalid_row` verdict instead.
  if coalesce(p_payload->>'quote_id', '')
     !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    raise exception 'invalid_row' using errcode = 'P0001';
  end if;

  -- delivery_address / delivery_slot / customer_name / customer_phone —
  -- the SAME jsonb-null-cure contract as push_create_quote (B10-1/v14):
  -- raise only for a non-string, non-null JSON value or a string > 280.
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

  -- The edit itself: one conditional UPDATE. `->>'k'` maps JSON null to
  -- SQL NULL, so absent and explicit-null keys both clear the column.
  -- status + discount_code re-checked HERE, under the row lock.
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

revoke all on function public.push_update_quote(text, jsonb) from public;
revoke all on function public.push_update_quote(text, jsonb) from anon;
revoke all on function public.push_update_quote(text, jsonb) from authenticated;
grant execute on function public.push_update_quote(text, jsonb) to service_role;

-- ── push_create_quote_batch v2 (B11-6): type dispatcher ───────────────────

CREATE OR REPLACE FUNCTION public.push_create_quote_batch(p_company_id text, p_batch jsonb)
 RETURNS TABLE(idempotency_key text, server_id uuid, server_updated_at bigint, error text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_row jsonb;
  v_key text;
  v_sid uuid;
  v_sat bigint;
begin
  if jsonb_typeof(p_batch) <> 'array' then
    raise exception 'invalid_batch' using errcode = 'P0001';
  end if;

  for v_row in select * from jsonb_array_elements(p_batch) loop
    v_key := coalesce(v_row->>'idempotency_key', '');
    if v_key = '' then
      idempotency_key := v_key;
      server_id := null;
      server_updated_at := null;
      error := 'missing_key';
      return next;
      continue;
    end if;

    v_sid := null;
    v_sat := null;
    begin
      -- v2 (B11-6): the payload's `type` picks the writer. `as q` +
      -- qualified columns: the RETURNS TABLE OUT params (server_id,
      -- server_updated_at) collide with the RPC's column names unqualified.
      case v_row->'payload'->>'type'
        when 'create_quote' then
          select q.server_id, q.server_updated_at
            into v_sid, v_sat
            from public.push_create_quote(p_company_id, v_row->'payload') as q;
        when 'update_quote' then
          select q.server_id, q.server_updated_at
            into v_sid, v_sat
            from public.push_update_quote(p_company_id, v_row->'payload') as q;
        else
          raise exception 'unsupported_type' using errcode = 'P0001';
      end case;
      error := null;
    exception when others then
      v_sid := null;
      v_sat := null;
      error := sqlerrm;
    end;

    idempotency_key := v_key;
    server_id := v_sid;
    server_updated_at := v_sat;
    return next;
  end loop;
end;
$function$;

revoke all on function public.push_create_quote_batch(text, jsonb) from public;
revoke all on function public.push_create_quote_batch(text, jsonb) from anon;
revoke all on function public.push_create_quote_batch(text, jsonb) from authenticated;
grant execute on function public.push_create_quote_batch(text, jsonb) to service_role;

-- INVARIANTS (enforced by scripts/check_function_drift.ps1 via canonical):
-- INVARIANT: from public.push_create_quote(
-- INVARIANT: from public.push_update_quote(
-- INVARIANT: unsupported_type
-- INVARIANT: when others
-- INVARIANT: security definer
-- INVARIANT: to service_role
