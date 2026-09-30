-- Wave 1 hardening (remediation 1.4 + 1.5 — SEC-02/SEC-04/SEC-05/SEC-12).
--
-- Verified pre-condition (audit 2026-09-30): NO Dart code writes
-- quotes/quote_items directly — every write flows edge function ->
-- service_role -> push_create_quote. Dropping the direct UPDATE path
-- therefore has near-zero breakage risk.
--
-- APPLY ONLY AFTER `supabase db dump` (live guest PII — destructive DDL
-- below). NOT YET APPLIED — needs a capable CLI token / dashboard run.

-- ── 1.4a: revoke direct UPDATE entirely ──────────────────────────────
drop policy if exists quotes_update on quotes;
drop policy if exists quote_items_update on quote_items;

-- ── 1.4b: tenant-tight identity ──────────────────────────────────────
-- quotes.id alone is the PK (client quote_id); adding (id, company_id)
-- lets quote_items reference the pair so a row can never hang under a
-- foreign tenant's quote.
alter table quotes
  add constraint quotes_id_company_uniq unique (id, company_id);

alter table quote_items
  drop constraint if exists quote_items_quote_id_fkey;
alter table quote_items
  add constraint quote_items_quote_company_fk
  foreign key (quote_id, company_id) references quotes (id, company_id)
  on delete cascade;

-- ── 1.4c: quote_items_insert must resolve to a same-tenant quote ──────
drop policy if exists quote_items_insert on quote_items;
create policy quote_items_insert on quote_items
  for insert with check (
    company_id in (select company_id from user_companies
                    where user_id = auth.uid()
                      and role in ('admin','manager','worker'))
    and exists (select 1 from quotes q
                 where q.id = quote_items.quote_id
                   and q.company_id = quote_items.company_id)
  );

-- ── 1.4d: totals are recomputed server-side (SEC-02) ─────────────────
-- The client payload still carries `total` (contract unchanged), but the
-- committed row no longer trusts it: each line's qty is priced from the
-- server's own products table, per the requested tier.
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
begin
  -- Defense in depth: the Edge Function already checked payload.company_id
  -- == X-Company-ID. Repeat here so the RPC can never write cross-tenant.
  if coalesce(p_payload->>'company_id', '') <> p_company_id then
    raise exception 'company_mismatch' using errcode = 'P0001';
  end if;

  -- Price every line from SERVER data before writing anything: an unknown
  -- code or a non-positive qty aborts the whole transaction (422 on the
  -- client — FINAL, never retried).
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
    case when p_payload->>'tier' = 'wholesale' then 0 else v_retail end,
    case when p_payload->>'tier' = 'wholesale' then v_wholesale else 0 end
  )
  on conflict (id) do nothing
  returning * into v_quote;

  if v_quote.id is null then
    -- Dedup hit (resend after a lost response): answer with the original
    -- row — but ONLY when it belongs to this tenant. A same-id row under a
    -- different company raises instead of leaking its timestamps (SEC-12).
    select * into v_quote from quotes
     where id = (p_payload->>'quote_id')::uuid and company_id = p_company_id;
    if v_quote.id is null then
      raise exception 'not_a_member' using errcode = 'P0001';
    end if;
    return query select v_quote.id, v_quote.updated_at;
    return;
  end if;

  -- Items ride nested in the payload; the product CODE was already resolved
  -- to the server row in the pricing loop above — re-resolve per line here
  -- (same query, same result) and insert under the composite FK.
  for v_line in select * from jsonb_array_elements(p_payload->'lines') loop
    select * into v_prod from products
     where company_id = p_company_id and code = v_line->>'code';
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, (v_line->>'price')::double precision);
  end loop;

  return query select v_quote.id, v_quote.updated_at;
end;
$$;

-- ── 1.5: lock the RPC down ───────────────────────────────────────────
-- Service_role (the edge functions) keeps EXECUTE; every client-facing role
-- loses it — direct `rpc/push_create_quote` calls answer 403.
revoke all on function push_create_quote(text, jsonb)
  from public, anon, authenticated;
grant execute on function push_create_quote(text, jsonb) to service_role;
alter function push_create_quote(text, jsonb) set search_path = public;
