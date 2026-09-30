-- TASK 29: push_create_quote_batch — per-row-autonomy batch wrapper.
--
-- TASK 27 §6 design, PM-approved: the batch RPC LOOPS the existing public
-- push_create_quote — the frozen RPC is NOT edited (its newest definition
-- stays 20261003000002, def_md5 ba14c36e39ee1493badd0e51cbc9ac69; verified
-- post-push). Each row runs inside its own subtransaction (BEGIN/EXCEPTION),
-- so one bad row can never roll back its siblings: rows commit or fail
-- INDEPENDENTLY — the core of per-row autonomy (TASK 28 client contract).
--
-- Envelope: p_batch = [ {"idempotency_key": "<uuid>", "payload": {…}}, … ]
--   - Correlation key travels IN the body (TASK 28); the TS caller correlates
--     responses by idempotency_key, NEVER by index.
--   - A row with a missing/blank key answers error 'missing_key' and the
--     batch continues — the envelope still succeeds (TASK 28 §7 test).
--   - WHEN OTHERS (not just P0001) keeps batch liveness for ANY error class;
--     the TS caller (TASK 30) classifies final-vs-retryable by error text —
--     SQL stays verdict-neutral.
--   - Non-array p_batch raises 'invalid_batch' (fail-closed; the TS caller
--     is expected to have validated the envelope — this is defense in depth).
--
-- Lockdown mirrors rl_hit v2 + push_create_quote: service_role-only EXECUTE.
-- Canonical: supabase/functions/_sql/canonical/push_create_quote_batch.sql
-- (invariants enforced by `melos run check:sql` from day one — DRIFT LESSON).

create or replace function public.push_create_quote_batch(p_company_id text, p_batch jsonb)
 returns table(idempotency_key text, server_id uuid, server_updated_at bigint, error text)
 language plpgsql
 security definer
 set search_path = ''
as $function$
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

revoke all on function public.push_create_quote_batch(text, jsonb) from public;
revoke all on function public.push_create_quote_batch(text, jsonb) from anon;
revoke all on function public.push_create_quote_batch(text, jsonb) from authenticated;
grant execute on function public.push_create_quote_batch(text, jsonb) to service_role;

-- INVARIANTS (enforced by scripts/check_function_drift.ps1 via canonical):
-- INVARIANT: from public.push_create_quote(
-- INVARIANT: when others
-- INVARIANT: security definer
-- INVARIANT: to service_role
