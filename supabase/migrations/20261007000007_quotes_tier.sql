-- TASK TIER-BRIDGE (2026-10-07): quotes.tier — the chosen tier is now
-- STORED at insert time, closing the "exact tier unknowable" gap (the
-- 2A1 header said "a tier column is future work if the exact tier number
-- is needed" — this is that column).
--
-- WHY: push_create_quote computes v_is_wholesale := (p_payload->>'tier'
-- = 'wholesale') but only wrote the two gross totals; notify_quote_event
-- reported payload 'total' as greatest(total_retail, total_wholesale),
-- which for post-4.6 rows (both gross tiers stored) is the RETAIL upper
-- bound, never the exact chosen-tier number.
--
-- ADDITIVE ONLY: one nullable column + one named check constraint + a
-- CONSERVATIVE backfill + two CREATE OR REPLACE function bodies. No
-- column drops, no type changes, no RLS changes, no payload-contract
-- change (the TS validator still treats any 'tier' other than
-- 'wholesale' as retail — unchanged, as today).
--
-- Backfill rule (deliberately UNAMBIGUOUS-ONLY): legacy pre-4.6 rows
-- carry the chosen tier as the ONLY non-zero total, so
--   tier = 'retail'    where total_retail > 0 and total_wholesale = 0
--   tier = 'wholesale' where total_wholesale > 0 and total_retail = 0
-- is exact for those. Rows with BOTH totals set (post-20261006000008
-- gross rows, and any zero/zero oddity) stay NULL — the exact tier is
-- genuinely unknowable from the stored data and we refuse to guess.
-- The column is nullable by design; NULL keeps the legacy behavior.
--
-- notify_quote_event changes (both additive-behavior-preserving):
--   'total' becomes the tier-aware expression — exact chosen-tier total
--   when tier IS known, the old greatest() upper bound when NULL
--   (legacy rows behave exactly as before);
--   + 'tier', new.tier — additive payload key (unknown payload keys are
--   ignored by the client tile). quote_id/ref/customer keys, both
--   trigger firings (INSERT + UPDATE OF status), and the revoke
--   statement are UNTOUCHED.
--
-- push_create_quote changes: ONE line-group only — the INSERT into
-- quotes now also writes tier (case on the already-computed
-- v_is_wholesale). Every other behavior byte-identical to the canonical
-- reference (supabase/functions/_sql/canonical/push_create_quote.sql,
-- captured live 2026-09-30, evolved through CORE-SERVER/B10-1); all
-- INVARIANT markers kept intact — `melos run check:sql` gates this.
--
-- APPLIED/PENDING tombstone: APPLIED 20261007000007 — reconciled 2026-10-09.

alter table public.quotes add column if not exists tier text;

alter table public.quotes
  add constraint quotes_tier_check check (tier in ('retail', 'wholesale'));

update public.quotes
   set tier = 'retail'
 where tier is null
   and total_retail > 0
   and total_wholesale = 0;

update public.quotes
   set tier = 'wholesale'
 where tier is null
   and total_wholesale > 0
   and total_retail = 0;

create or replace function public.push_create_quote(p_company_id text, p_payload jsonb)
 returns table(server_id uuid, server_updated_at bigint)
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_quote quotes;
  v_line  jsonb;
  v_prod  products;
  v_retail double precision := 0;
  v_wholesale double precision := 0;
  v_unit double precision;
  v_snapshot double precision;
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
    if v_is_wholesale then
      v_snapshot := coalesce(v_prod.wholesale_price, v_prod.retail_price);
    else
      v_snapshot := v_prod.retail_price;
    end if;
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot, note)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, v_snapshot, v_line->>'note');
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
begin
  v_payload := jsonb_build_object(
    'quote_id', new.id,
    'ref', new.id::text,
    'customer', new.customer_name,
    'total', case when new.tier = 'wholesale' then new.total_wholesale
                  when new.tier = 'retail' then new.total_retail
                  else greatest(new.total_retail, new.total_wholesale) end,
    'tier', new.tier
  );

  if (tg_op = 'INSERT') then
    -- §1 quote_submitted: one row per company admin. The WHEN clause on
    -- the trigger already excludes draft inserts.
    insert into public.notifications (company_id, user_id, type, payload)
    select new.company_id, uc.user_id, 'quote_submitted',
           v_payload || jsonb_build_object('status', new.status)
      from user_companies uc
     where uc.company_id = new.company_id
       and uc.role = 'admin';
    return new;
  elsif (tg_op = 'UPDATE') then
    -- §2 recipient A: the quote owner — skipped entirely for guest quotes
    -- (user_id IS NULL has no recipient row to address).
    if new.user_id is not null then
      insert into public.notifications (company_id, user_id, type, payload)
      values (new.company_id, new.user_id, 'quote_status',
              v_payload || jsonb_build_object(
                'status', new.status, 'prev', old.status));
    end if;
    -- §2 recipient set B: the company admins (same roster as §1).
    insert into public.notifications (company_id, user_id, type, payload)
    select new.company_id, uc.user_id, 'quote_status',
           v_payload || jsonb_build_object(
             'status', new.status, 'prev', old.status)
      from user_companies uc
     where uc.company_id = new.company_id
       and uc.role = 'admin';
    return new;
  end if;
  return new;
end;
$$;

revoke all on function public.notify_quote_event()
  from public, anon, authenticated;

create or replace trigger quotes_notify_submitted
  after insert on public.quotes
  for each row
  when (new.status <> 'draft')
  execute function public.notify_quote_event();

create or replace trigger quotes_notify_status
  after update of status on public.quotes
  for each row
  when (old.status is distinct from new.status)
  execute function public.notify_quote_event();
