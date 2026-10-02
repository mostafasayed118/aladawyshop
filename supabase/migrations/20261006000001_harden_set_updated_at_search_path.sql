-- DB-HARDEN (2026-10-02): pin search_path on set_updated_at
-- (function search_path FLAG from the VERIFY advisors table).
--
-- Defined in 20260929000000_schema.sql:100-106 WITHOUT a search_path pin
-- (live pg_get_functiondef 2026-10-02 confirms: LANGUAGE plpgsql, no SET).
-- SECURITY is not the issue here (it is a plain invoker-rights trigger
-- function), but an unset search_path makes the function's internal name
-- resolution environment-dependent (function search_path advisor FLAG).
--
-- The pin: `set search_path = ''` — only pg_catalog stays reachable
-- (always searched implicitly). The body references ONLY pg_catalog
-- (now(), extract, ::bigint cast), so behavior is BYTE-IDENTICAL:
-- same updated_at value, same trigger firing on
-- products/quotes/quote_items/conversations (CREATE OR REPLACE keeps the
-- function oid — the four existing triggers keep resolving to it).
-- Repo precedent: messages_fill_sender_name + conversations_guard_update
-- use `set search_path = ''` (20261003000006_group_chat_schema.sql).
--
-- Down-note: re-create WITHOUT the SET clause
-- (verbatim from 20260929000000_schema.sql:100-106).
--
-- NOT YET APPLIED — apply only in a PM-approved live window.

create or replace function public.set_updated_at() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = (extract(epoch from now()) * 1000)::bigint;
  return new;
end;
$$;
