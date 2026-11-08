-- RLS-AUTO-IDENT (2026-11-07) — make the RLS auto-enable event trigger
-- identifier-SAFE.
--
-- STATUS: **PENDING — needs a PM-approved live window** (repo rule: live DDL
-- only via a migration + window; the previous definition is captured verbatim
-- in 20261006000003 and stays the live body until this one is applied).
--
-- WHY (audit 2026-11-06, security info-finding): the captured body ran
--
--     EXECUTE format('alter table if exists %s enable row level security',
--                    cmd.object_identity);
--
-- `%s` is raw substitution, not identifier quoting. `object_identity` is
-- Postgres-generated (not user input) so this was never exploitable, but it
-- also silently BREAKS for a table whose name needs quoting (mixed case,
-- spaces, a reserved word): `alter table if exists My Table ...` is a syntax
-- error, and the trigger's EXCEPTION handler would swallow it into a LOG —
-- i.e. RLS silently NOT enabled on that table.
--
-- FIX: resolve the OID to (namespace, relation) from the catalog and emit
-- `%I.%I`. That both quotes correctly and drops the schema-qualified-string
-- parsing problem entirely (`%I` on 'public.foo' would produce "public.foo",
-- a single identifier — the trap this avoids).
--
-- Behaviour is otherwise IDENTICAL: same trigger tags, same exception
-- swallowing + RAISE LOG, same SECURITY DEFINER + empty search_path.

create or replace function public.rls_auto_enable()
 returns event_trigger
 language plpgsql
 security definer
 set search_path = ''
as $function$
declare
  cmd record;
  rel_schema text;
  rel_name text;
begin
  for cmd in
    select *
    from pg_event_trigger_ddl_commands()
    where command_tag in ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      and object_type in ('table','partitioned table')
  loop
     if cmd.schema_name is not null and cmd.schema_name = 'public' then
      -- OID -> catalog names (never a string-split of object_identity).
      select n.nspname, c.relname
        into rel_schema, rel_name
        from pg_catalog.pg_class c
        join pg_catalog.pg_namespace n on n.oid = c.relnamespace
       where c.oid = cmd.objid;

      if rel_schema is not null and rel_name is not null then
        begin
          execute format(
            'alter table if exists %I.%I enable row level security',
            rel_schema, rel_name
          );
          raise log 'rls_auto_enable: enabled RLS on %.%', rel_schema, rel_name;
        exception
          when others then
            raise log 'rls_auto_enable: failed to enable RLS on %.%', rel_schema, rel_name;
        end;
      else
        raise log 'rls_auto_enable: could not resolve oid % (%)', cmd.objid, cmd.object_identity;
      end if;
     else
        raise log 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     end if;
  end loop;
end;
$function$;

-- `create or replace` keeps the existing ACL; restate it anyway so the file is
-- self-sufficient on a fresh replay.
revoke all on function public.rls_auto_enable() from public;
-- Event triggers fire as the owner/system; no client needs EXECUTE.

-- APPLIED / PENDING tombstone (updated at apply time by the PM window):
--   PENDING as of 2026-11-07.
-- Behaviour proof for the window (no PII): in a transaction,
--   create table public."Mixed Case Probe"();
--   select relrowsecurity from pg_class where relname = 'Mixed Case Probe';
--   -- expect t. Before this migration the same probe logs a syntax error and
--   -- leaves relrowsecurity = false.
--   rollback;
