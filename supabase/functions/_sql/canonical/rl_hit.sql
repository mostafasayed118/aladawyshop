-- canonical — migrations must keep these invariants.
-- Source: pg_get_functiondef('public.rl_hit(text,text,bigint,int)'::regprocedure),
-- captured verbatim from live 2026-09-30 (TASK 20, rl_hit v2). SECURITY DEFINER
-- with search_path='' — table references MUST stay public.-qualified (the 42P01
-- canary lesson, TASK 17b). 4-arg signature: p_max was dead in SQL; the limit
-- comparison lives TS-side (_shared/http.ts rateLimit()).
-- This file is REFERENCE ONLY — never applied by `db push` (it lives outside
-- supabase/migrations/). `melos run check:sql` (scripts/check_function_drift.ps1)
-- fails any migration whose NEWEST definition of this function drops an
-- INVARIANT marker listed at the bottom.

CREATE OR REPLACE FUNCTION public.rl_hit(p_namespace text, p_bucket text, p_window_id bigint, p_increment integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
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
$function$

-- INVARIANTS (substring, case-insensitive — must appear in the NEWEST
-- migration definition of this function):
-- INVARIANT: public.rate_limit_hits
-- INVARIANT: security definer
-- INVARIANT: do update set hits = r.hits + excluded.hits
-- INVARIANT: where window_id < p_window_id - 1
