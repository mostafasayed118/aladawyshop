-- canonical — migrations must keep these invariants.
-- Source: pg_get_functiondef('public.push_create_quote(text,jsonb)'::regprocedure),
-- captured verbatim from live 2026-09-30 (TASK 18b/19; def_md5
-- ba14c36e39ee1493badd0e51cbc9ac69), then evolved by TASK QUOTES-PUSH
-- (2026-10-04): + quotes.user_id owner attribution (NULL-tolerant —
-- payloads without user_id keep working) and BOTH computed totals written
-- (§4.6 — the tier case-zeroing is deleted; never zero a tier again),
-- then evolved by T2a (2026-10-06): + per-line note — quote_items.note
-- (20261006000005) with the SAME note contract as the TS validator
-- (push_outbox_batch v13 validNote: string ≤280 else invalid_lines).
-- Re-capture verbatim from live in the PM window after the migration
-- (20261006000005) applies.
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
    -- T2a note contract (mirrors push_outbox_batch v13 validNote): the key
    -- is always emitted by the Dart builder — JSON null/absent pass; a
    -- non-string JSON value or a string over 280 chars is invalid_lines.
    if v_line->'note' is not null
       and jsonb_typeof(v_line->'note') <> 'string' then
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

  -- QUOTES-PUSH (2026-10-04): owner attribution + BOTH computed totals.
  -- user_id is NULL-tolerant: a payload without it writes NULL (legacy/
  -- company payloads keep working); both computed totals are stored — the
  -- old `case when v_is_wholesale then 0 ...` zeroing of the non-chosen
  -- tier is gone. Never zero a tier again.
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
    -- T2a: the note rides per line — `->>` maps JSON null AND absent to SQL
    -- NULL, so legacy payloads persist NULL unchanged.
    insert into quote_items (company_id, quote_id, product_id, qty, price_snapshot, note)
    values (p_company_id, v_quote.id, v_prod.id::text,
            (v_line->>'qty')::int, v_snapshot, v_line->>'note');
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
