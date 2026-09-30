-- TASK 17b: fix rl_hit for `SET search_path = ''`.
-- TASK 17 canary proof: 31× 500 — plpgsql body referenced the table
-- UNQUALIFIED, which is unresolvable under an empty search_path
-- (`ERROR 42P01: relation "rate_limit_hits" does not exist`, proven by
-- direct SQL). Same signature, same grants (restated); the body now
-- references the table as public.rate_limit_hits. No pg_catalog calls
-- exist in the body, so none need qualifying.

create or replace function public.rl_hit(
  p_namespace text,
  p_bucket text,
  p_window_id bigint,
  p_increment int,
  p_max int
) returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_hits int;
begin
  insert into public.rate_limit_hits as r (namespace, bucket, window_id, hits)
  values (p_namespace, p_bucket, p_window_id, p_increment)
  on conflict (namespace, bucket, window_id)
  do update set hits = r.hits + excluded.hits
  returning hits into v_hits;

  delete from public.rate_limit_hits
  where namespace = p_namespace and bucket = p_bucket
    and window_id < p_window_id;

  return v_hits;
end;
$$;

revoke all on function public.rl_hit(text, text, bigint, int, int) from public;
revoke all on function public.rl_hit(text, text, bigint, int, int) from anon;
revoke all on function public.rl_hit(text, text, bigint, int, int) from authenticated;
grant execute on function public.rl_hit(text, text, bigint, int, int) to service_role;
