-- TASK 20 (audit #2 #2+#3): rl_hit v2 — identity/retention hardening.
--
-- Changes vs 20261003000001:
-- - 4-arg signature: `p_max` DROPPED (it was dead in the SQL body — the
--   limit comparison lives TS-side in _shared/http.ts rateLimit()).
-- - Retention: cleanup deletes by window age across the WHOLE table
--   (window_id < p_window_id - 1), NOT scoped to the calling
--   (namespace, bucket) — spoofed/orphaned buckets can no longer grow
--   forever. Windows are epoch-based (identical scale for every caller),
--   so cross-namespace pruning is safe; each window keeps its previous
--   window's rows for in-flight lag.
-- - Identity is NOT a function concern (the TS caller chooses the bucket
--   from platform-authoritative headers — see _shared/http.ts clientIp).
-- - Unchanged invariants: qualified public.rate_limit_hits under
--   search_path='' (42P01 canary, TASK 17b), atomic upsert-increment.
-- - Ends with DROP of the old 5-arg overload: exactly ONE rl_hit must
--   remain (verified via pg_proc after push).

CREATE OR REPLACE FUNCTION public.rl_hit(p_namespace text, p_bucket text, p_window_id bigint, p_increment integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = ''
AS $function$
declare
  v_hits int;
begin
  insert into public.rate_limit_hits as r (namespace, bucket, window_id, hits)
  values (p_namespace, p_bucket, p_window_id, p_increment)
  on conflict (namespace, bucket, window_id)
  do update set hits = r.hits + excluded.hits
  returning hits into v_hits;

  delete from public.rate_limit_hits
  where window_id < p_window_id - 1;

  return v_hits;
end;
$function$;

REVOKE ALL ON FUNCTION public.rl_hit(text, text, bigint, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.rl_hit(text, text, bigint, integer) FROM anon;
REVOKE ALL ON FUNCTION public.rl_hit(text, text, bigint, integer) FROM authenticated;
GRANT EXECUTE ON FUNCTION public.rl_hit(text, text, bigint, integer) TO service_role;

-- The old 5-arg overload must not linger (TASK 18 lesson: exactly one
-- definition per protected RPC, repo = single truth).
DROP FUNCTION IF EXISTS public.rl_hit(text, text, bigint, integer, integer);
