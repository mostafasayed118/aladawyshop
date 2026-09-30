-- TASK 17: Postgres-backed rate limiter (shared truth across Edge isolates).
-- History: the in-memory Map in _shared/http.ts is per-isolate — a 62-request
-- burst crossed isolates with zero 429s (unenforceable, TASK 15 finding).
-- Deno.openKv() does not exist in the Edge Runtime (TypeError live, types
-- only) — TASK 16 incident. Both functions need this DB anyway, so a
-- DB-backed limiter adds no new failure mode; limiter failure = fail closed.

create table if not exists rate_limit_hits (
  namespace text not null,
  bucket text not null,
  window_id bigint not null,
  hits int not null default 0,
  primary key (namespace, bucket, window_id)
);

alter table rate_limit_hits enable row level security;

-- Atomic increment for one (namespace, bucket, window). Returns the new
-- count so the caller answers 429 with Retry-After on hits > p_max.
-- Second statement cheap-deletes closed windows for the same bucket, so
-- the table stays bounded without a cron.
create or replace function rl_hit(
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
  insert into rate_limit_hits as r (namespace, bucket, window_id, hits)
  values (p_namespace, p_bucket, p_window_id, p_increment)
  on conflict (namespace, bucket, window_id)
  do update set hits = r.hits + excluded.hits
  returning hits into v_hits;

  delete from rate_limit_hits
  where namespace = p_namespace and bucket = p_bucket
    and window_id < p_window_id;

  return v_hits;
end;
$$;

-- ONLY the service-role path (Edge Functions) may call the limiter or see
-- the table; clients get nothing (RLS on + zero policies + revokes).
revoke all on function rl_hit(text, text, bigint, int, int) from public;
revoke all on function rl_hit(text, text, bigint, int, int) from anon;
revoke all on function rl_hit(text, text, bigint, int, int) from authenticated;
grant execute on function rl_hit(text, text, bigint, int, int) to service_role;

revoke all on rate_limit_hits from public;
revoke all on rate_limit_hits from anon;
revoke all on rate_limit_hits from authenticated;
