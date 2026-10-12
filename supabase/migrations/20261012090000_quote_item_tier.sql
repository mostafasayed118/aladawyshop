-- TASK E4-PERLINE (2026-10-12): per-line tier — quote_items.tier.
--
-- WHY: the owner approved the FULL PER-LINE TIER wave — a cart may mix
-- retail and wholesale lines (mixed carts SUPPORTED; the old submit-block
-- idea is retired). Each line stamps its tier at add time (the client
-- emits line.tier concretely, always), the server snapshots THAT line's
-- tier, and the quote-level tier stays as-payload (the submit default).
--
-- ADDITIVE ONLY: one nullable column + one named check constraint + two
-- CREATE OR REPLACE function bodies. NO backfill (legacy rows keep tier
-- NULL = "pre-per-line"; the client infers for them), no type changes,
-- no RLS changes, no new verdict tokens (off-value lines raise the SAME
-- `invalid_lines` FINAL verdict the TS layer already classifies).
--
-- push_create_quote changes (everything else byte-identical to the
-- canonical reference — both totals, coupon cap, usage limit, dedup,
-- quote-level tier):
--   - line-loop tier validation: the SAME jsonb-null cure as note
--     (absent AND JSON null pass); a non-string JSON value or a string
--     outside ('retail','wholesale') -> invalid_lines;
--   - the items snapshot resolves the LINE's tier first
--     (coalesce(v_line->>'tier', quote default)); wholesale still falls
--     back to retail per-row when the product carries no wholesale price
--     (the old quote-level branch's exact posture, now per line);
--   - the quote_items INSERT gains the tier column and stores the
--     RESOLVED concrete value (never null on the fresh-insert path).
--
-- notify_quote_event changes (one expression only): 'total' becomes the
-- per-quote payable — sum(price_snapshot * qty) over this quote's items,
-- exact for legacy AND mixed carts — with the existing tier-aware case
-- as the coalesce fallback (tier-NULL legacy rows keep the old bounds
-- behavior). The 'tier' payload key is UNCHANGED.
--
-- Mirrors: supabase/functions/_sql/canonical/push_create_quote.sql +
-- notify_quote_event.sql re-captured to this body (all 22 + 7 invariant
-- markers kept verbatim, new per-line markers appended) —
-- `melos run check:sql` gates this.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-12 (PM live window: applied
-- via MCP apply_migration with this file's verbatim content; the MCP's
-- own stamp 20261012082247 was repaired to the repo version 20261012090000
-- with statements=null so remote = repo; Docker was DOWN so the dump-first
-- was replaced by the sanctioned live-inventory artifact + the
-- git-referenced rollback (pre-change function bodies = the canonical
-- files at f52be17); behavioral probes ALL GREEN: mixed per-line tiers
-- stored (23/wholesale + 245/retail), INSERT notify total = the tier-case
-- fallback 288 (DISCLOSED LIMITATION: quote_items does not exist at
-- INSERT-trigger time, so submitted-event totals keep the quote-level
-- case; the exact snapshot sum holds on every UPDATE event), UPDATE
-- notify total = the exact mixed snapshot sum (291), legacy payloads
-- accepted with the quote-default tier, off-value line tier ->
-- invalid_lines FINAL, resend/dedup echoes the original row with zero
-- item duplication; probe rows deleted, counts verified back to
-- 39/30/8/8).

alter table public.quote_items add column if not exists tier text;

alter table public.quote_items
  add constraint quote_items_tier_check check (tier in ('retail', 'wholesale'));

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

create or replace function public.notify_quote_event()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_payload jsonb;
  v_outbox_ids uuid[] := '{}'::uuid[];
begin
  v_payload := jsonb_build_object(
    'quote_id', new.id,
    'ref', new.id::text,
    'customer', new.customer_name,
    'total', coalesce((select sum(price_snapshot * qty) from quote_items where quote_id = new.id),
                      case when new.tier = 'wholesale' then new.total_wholesale
                           when new.tier = 'retail' then new.total_retail
                           else greatest(new.total_retail, new.total_wholesale) end),
    'tier', new.tier
  );

  if (tg_op = 'INSERT') then
    -- §1 quote_submitted: one row per company admin. The WHEN clause on
    -- the trigger already excludes draft inserts.
    with ins as (
      insert into public.notifications (company_id, user_id, type, payload)
      select new.company_id, uc.user_id, 'quote_submitted',
             v_payload || jsonb_build_object('status', new.status)
        from user_companies uc
       where uc.company_id = new.company_id
         and uc.role = 'admin'
      returning id
    )
    select coalesce(array_agg(id), '{}'::uuid[]) into v_outbox_ids from ins;
    begin
      insert into public.push_outbox (notification_id)
      select unnest(v_outbox_ids);
    exception when others then
      null; -- 2C-3: a missed push is better than a failed quote (log-free)
    end;
    return new;
  elsif (tg_op = 'UPDATE') then
    -- §2 recipient A: the quote owner — skipped entirely for guest quotes
    -- (user_id IS NULL has no recipient row to address).
    if new.user_id is not null then
      with ins as (
        insert into public.notifications (company_id, user_id, type, payload)
        values (new.company_id, new.user_id, 'quote_status',
                v_payload || jsonb_build_object(
                  'status', new.status, 'prev', old.status))
        returning id
      )
      select coalesce(array_agg(id), '{}'::uuid[]) into v_outbox_ids from ins;
      begin
        insert into public.push_outbox (notification_id)
        select unnest(v_outbox_ids);
      exception when others then
        null; -- 2C-3: a missed push is better than a failed quote (log-free)
      end;
    end if;
    -- §2 recipient set B: the company admins (same roster as §1).
    with ins as (
      insert into public.notifications (company_id, user_id, type, payload)
      select new.company_id, uc.user_id, 'quote_status',
             v_payload || jsonb_build_object(
               'status', new.status, 'prev', old.status)
        from user_companies uc
       where uc.company_id = new.company_id
         and uc.role = 'admin'
      returning id
    )
    select coalesce(array_agg(id), '{}'::uuid[]) into v_outbox_ids from ins;
    begin
      insert into public.push_outbox (notification_id)
      select unnest(v_outbox_ids);
    exception when others then
      null; -- 2C-3: a missed push is better than a failed quote (log-free)
    end;
    return new;
  end if;
  return new;
end;
$$;

revoke all on function public.notify_quote_event()
  from public, anon, authenticated;
