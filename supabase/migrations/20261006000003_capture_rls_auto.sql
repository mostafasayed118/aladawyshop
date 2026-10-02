-- DB-HARDEN (2026-10-02): IDEMPOTENT CAPTURE of the live RLS auto-enable
-- mechanism — function `rls_auto_enable()` + event trigger `ensure_rls` —
-- exactly as both stand LIVE today. Neither object exists in ANY repo
-- migration (drift: both born out-of-band, dashboard era). This migration
-- converges fresh replays and the existing DB WITHOUT changing live
-- behavior: on the existing DB every statement is a no-op-equivalent
-- (CREATE OR REPLACE with the IDENTICAL body; DROP IF EXISTS + CREATE of
-- the IDENTICAL event trigger — event triggers have no CREATE-OR-REPLACE).
--
-- Introspected live 2026-10-02 (read-only):
--   function      = pg_get_functiondef('public.rls_auto_enable()'::regprocedure)
--                   captured BYTE-VERBATIM below (body + attributes:
--                   RETURNS event_trigger, plpgsql, SECURITY DEFINER,
--                   SET search_path TO 'pg_catalog') — ZERO edits; the only
--                   addition is the statement-terminating ';'.
--   event trigger = pg_event_trigger: ensure_rls / ddl_command_end /
--                   enabled 'O' / handler rls_auto_enable() / tags exactly
--                   ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO').
--   drift sweep   = pg_event_trigger holds ONLY this one user trigger (all
--                   others are Supabase platform-native: pgrst_*, issue_*);
--                   pg_proc has no other rls*/ensure* function in public.
--
-- Precedent: S-SEC #3a capture `20261005000001_ssec_pack_quotes_capture.sql`
-- (same provenance pattern: introspect live read-only, re-declare verbatim,
-- guard idempotently). Finding source: DB-HARDEN report (rls-auto-enable
-- drift).
--
-- Trigger semantics, name, tags, timing and handler are byte-identical to
-- live; the DROP+CREATE of the event trigger runs inside the migration
-- transaction (no observable gap).
--
-- NOT YET APPLIED — apply only in a PM-approved live window.

CREATE OR REPLACE FUNCTION public.rls_auto_enable()
 RETURNS event_trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  cmd record;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        EXECUTE format('alter table if exists %s enable row level security', cmd.object_identity);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$function$;

drop event trigger if exists ensure_rls;

create event trigger ensure_rls
  on ddl_command_end
  when tag in ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
  execute function rls_auto_enable();
