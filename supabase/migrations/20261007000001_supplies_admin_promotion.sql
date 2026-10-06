-- TASK: SUPPLIES-ADMIN — promote al3***@gmail.com to admin on supplies (NOTIF roster fix)
-- OWNER APPROVAL: supplies 0-admins finding (NOTIF 2A1, proven live) — quote_submitted
-- notifications on supplies had no recipient (0 admins on company_id='supplies').
-- Scope: ONE UPDATE on public.user_companies (role worker→admin). No INSERT, no
-- schema change, no RLS change. Idempotent on re-run (same UPDATE, same target row).
-- TOMBSTONE: APPLIED — SUPPLIES-ADMIN live window. Applied via MCP apply_migration
-- (stamped 20261006155929), then that entry was marked reverted via
-- `supabase migration repair` and the identical content re-applied via linked
-- `supabase db push` so the ledger records THIS repo stamp (20261007000001).

update public.user_companies
set role = 'admin'
where company_id = 'supplies'
  and user_id = '01bc0e92-2723-4e3e-836a-37acebe2a9a5';
