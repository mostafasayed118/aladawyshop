-- TASK 18b: reconciles repo to live body (manual hotfix); restores
-- tier-aware server snapshot reverted by 20260930120000 (audit #2 #4).
--
-- PROVENANCE: captured verbatim from live via pg_get_functiondef
-- 2026-09-30, pre-push def_md5 = ba14c36e39ee1493badd0e51cbc9ac69.
-- The live body existed in NO git blob (provenance check, TASK 18b
-- Step 1) and was modified out-of-band between captures — see TASK 19.
-- Logic = 20260930072604's server-side snapshot (client `price` is
-- accepted but NEVER reaches price_snapshot); dedup/tenant checks are
-- 20260930120000's. CREATE OR REPLACE preserves grants; the revoke/grant
-- block below restates the 20260930120000 lockdown for fresh replays.

CREATE OR REPLACE FUNCTION public.push_create_quote(p_company_id text, p_payload jsonb)
 RETURNS TABLE(server_id uuid, server_updated_at bigint)
 LANGUAGE plpgsql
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
begin
  if coalesce(p_payload->>'company_id', '') <> p_company_id then
    raise exception 'company_mismatch' using errcode = 'P0001';
  end if;

  v_is_wholesale := (p_payload->>'tier' = 'wholesale');

  for v_line in select * from jsonb_array_elements(p_payload->'lines') loop
    if (v_line->>'qty')::int is null or (v_line->>'qty')::int <= 0 then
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

  insert into quotes (id, company_id, status, total_retail, total_wholesale)
  values (
    (p_payload->>'quote_id')::uuid,
    p_company_id,
    'sent',
    case when v_is_wholesale then 0 else v_retail end,
    case when v_is_wholesale then v_wholesale else 0 end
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

  for v_line in select * from jsonb_array_elements(p_payload->'lines') loop
    select * into v_prod from products
     where company_id = p_company_id and code = v_line->>'code';
    if v_is_wholesale then
      v_snapshot := coalesce(v_prod.wholesale_price, v_prod.retail_price);
    else
      v_snapshot := v_prod.retail_price;
    end if;
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, v_snapshot);
  end loop;

  return query select v_quote.id, v_quote.updated_at;
end;
$$;

-- Keep the lockdown from 20260930120000 (service_role-only EXECUTE).
revoke all on function push_create_quote(text, jsonb)
  from public, anon, authenticated;
grant execute on function push_create_quote(text, jsonb) to service_role;
