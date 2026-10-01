-- TASK QUOTES-PUSH (2026-10-04): quote owner attribution + both totals.
--
-- 1. quotes.user_id (nullable, FK auth.users ON DELETE SET NULL): the push
--    payload carries user_id (client contract, parallel session). The RPC
--    reads it NULL-tolerantly — legacy/company payloads without it keep
--    working (NULL::uuid = NULL); attribution only, never authorization
--    (the company_mismatch tenant gate is unchanged).
-- 2. §4.6: BOTH computed totals are written (v_retail AND v_wholesale); the
--    tier case-zeroing that zeroed the non-chosen column is deleted — a
--    tier is never zeroed again.
--
-- Carries the FULL updated definition and becomes the newest
-- push_create_quote definition (supersedes 20261003000002; canonical
-- supabase/functions/_sql/canonical/push_create_quote.sql mirrors it).
-- Security posture restated: SECURITY DEFINER (now explicit so fresh
-- replays match the contract) + pinned search_path + service_role-only
-- EXECUTE + idempotent ON CONFLICT DO NOTHING.
-- NOT YET APPLIED — apply only in a PM-approved live window.

alter table quotes
  add column if not exists user_id uuid references auth.users(id) on delete set null;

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

  -- QUOTES-PUSH: owner attribution (NULL-tolerant) + BOTH computed totals
  -- (§4.6 — the `case when v_is_wholesale then 0 ...` tier zeroing is gone;
  -- never zero a tier again).
  insert into quotes (id, company_id, user_id, status, total_retail, total_wholesale)
  values (
    (p_payload->>'quote_id')::uuid,
    p_company_id,
    (p_payload->>'user_id')::uuid,
    'sent',
    v_retail,
    v_wholesale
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

-- Keep the lockdown: service_role-only EXECUTE (20260930120000, restated by
-- 20261003000002) + SECURITY DEFINER made explicit for fresh replays.
revoke all on function push_create_quote(text, jsonb)
  from public, anon, authenticated;
grant execute on function push_create_quote(text, jsonb) to service_role;
