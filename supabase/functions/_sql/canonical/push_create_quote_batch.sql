-- canonical — migrations must keep these invariants.
-- Source: pg_get_functiondef('public.push_create_quote_batch(text,jsonb)'::regprocedure),
-- captured verbatim from live 2026-09-30 (TASK 29; def_md5 7f38dce9195ee713e5489d532242a563).
-- This file is REFERENCE ONLY — never applied by `db push` (it lives outside
-- supabase/migrations/). `melos run check:sql` (scripts/check_function_drift.ps1)
-- fails any migration whose NEWEST definition of this function drops an
-- INVARIANT marker listed at the bottom.
--
-- Semantics (TASK 27 §6 / TASK 28 client contract): per-row autonomy — the
-- batch LOOPS the frozen public.push_create_quote per row inside a
-- subtransaction; one bad row never rolls back siblings. Verdicts correlate
-- by idempotency_key (in-body), error text classified TS-side (TASK 30).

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
      -- `as q` + qualified columns: the RETURNS TABLE OUT params (server_id,
      -- server_updated_at) collide with the RPC's column names unqualified.
      select q.server_id, q.server_updated_at
        into v_sid, v_sat
        from public.push_create_quote(p_company_id, v_row->'payload') as q;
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

-- INVARIANTS (substring, case-insensitive — must appear in the NEWEST
-- migration definition of this function):
-- INVARIANT: from public.push_create_quote(
-- INVARIANT: when others
-- INVARIANT: security definer
-- INVARIANT: to service_role
