-- push_outbox_batch (S3) — the atomic create_quote write.
-- The Edge Function `push_outbox_batch` validates auth/membership/role and
-- payload shape, then delegates the ENTIRE write to this RPC: one call = one
-- transaction = quotes + quote_items commit or roll back together (mirrors
-- the client-side Drift transaction in QuoteService).
--
-- Idempotency: quotes.id IS the client quote_id (schema: "idempotent retry =
-- same row"). The outbox row's immutable payload guarantees a resend with the
-- same Idempotency-Key carries the same quote_id, so the PK branch returns
-- the ORIGINAL committed row (200 semantics) — never 409, never a second
-- partial write.

create or replace function push_create_quote(p_company_id text, p_payload jsonb)
returns table (server_id uuid, server_updated_at bigint)
language plpgsql
as $$
declare
  v_quote quotes;
  v_line  jsonb;
  v_prod  products;
begin
  -- Defense in depth: the Edge Function already checked payload.company_id
  -- == X-Company-ID. Repeat here so the RPC can never write cross-tenant.
  if coalesce(p_payload->>'company_id', '') <> p_company_id then
    raise exception 'company_mismatch' using errcode = 'P0001';
  end if;

  insert into quotes (id, company_id, status, total_retail, total_wholesale)
  values (
    (p_payload->>'quote_id')::uuid,
    p_company_id,
    'sent',
    case when p_payload->>'tier' = 'wholesale'
         then 0 else (p_payload->>'total')::double precision end,
    case when p_payload->>'tier' = 'wholesale'
         then (p_payload->>'total')::double precision else 0 end
  )
  on conflict (id) do nothing
  returning * into v_quote;

  if v_quote.id is null then
    -- Dedup hit (resend after a lost response): answer with the original row.
    select * into v_quote from quotes where id = (p_payload->>'quote_id')::uuid;
    return query select v_quote.id, v_quote.updated_at;
    return;
  end if;

  -- Items ride nested in the payload; resolve the client product CODE to the
  -- server products.id (schema §quote_items: "resolving it is the push
  -- function's job (S2)"). Any failure here rolls the quote insert back too.
  for v_line in select * from jsonb_array_elements(p_payload->'lines') loop
    select * into v_prod from products
     where company_id = p_company_id and code = v_line->>'code';
    if v_prod.id is null then
      raise exception 'unknown_product:%', v_line->>'code' using errcode = 'P0001';
    end if;
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, (v_line->>'price')::double precision);
  end loop;

  return query select v_quote.id, v_quote.updated_at;
end;
$$;
