-- Follow-up hardening (audit 2026-09-30: H2 price trust + H3 direct DELETE).
--
-- H2: `push_create_quote` recomputed totals server-side but still stored the
-- client-supplied `price` into `quote_items.price_snapshot` — a client could
-- lie per-line margin. The snapshot now comes from the server's own products
-- row (tier-aware), matching the totals logic. Payload contract unchanged
-- (client `price` still accepted, simply ignored).
--
-- H3: direct `DELETE /rest/v1/quotes|quote_items` bypassed the outbox/RPC.
-- All writes flow edge function -> service_role -> RPC, so direct DELETE is
-- narrowed to `admin` only (was admin/manager). Direct UPDATE stays dropped
-- (20260930120000); INSERT stays worker+ (outbox path needs it for now).
--
-- APPLY ONLY AFTER `supabase db dump`. Additive + policy-narrowing only.

-- ── H3: DELETE = admin only ──────────────────────────────────────────
drop policy if exists quotes_delete on quotes;
create policy quotes_delete on quotes
  for delete using (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role = 'admin')
  );

drop policy if exists quote_items_delete on quote_items;
create policy quote_items_delete on quote_items
  for delete using (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role = 'admin')
  );

-- ── H2: price_snapshot from server, tier-aware ────────────────────────
create or replace function push_create_quote(p_company_id text, p_payload jsonb)
returns table (server_id uuid, server_updated_at bigint)
language plpgsql
set search_path = public
as $$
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
    -- Server truth, tier-aware. Client `price` is ignored by design.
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
alter function push_create_quote(text, jsonb) set search_path = public;
