-- TASK CONTACT-ADMIN-1 (2026-10-01; timestamp ordered after the contact
-- table's 20261003120000): pack_contact_admin_select RLS policy.
--
-- Mirrors pack_quotes_admin_select (20260930150000_pack_admin_rls.sql) for
-- the contact section: pack admins may SELECT contact messages sent to
-- their own company through the contact form. pack_contact_messages has no
-- company_id column (the whole table IS the pack tenant — see
-- 20261003120000_pack_contact_messages.sql), so "own company" here means
-- the caller holds an admin membership on company 'pack'. user_companies
-- is the ONLY membership source (multitenancy.md §4).
--
-- Least privilege: SELECT only. No INSERT/UPDATE/DELETE — writes stay
-- service_role-only through the pack-contact Edge Function (unchanged),
-- and the 20261003120000 revokes from public/anon stand.
--
-- ADDITIVE and safe to apply before any client ships: with zero matching
-- membership rows the policy simply matches nothing (anon reads stay []).

create policy pack_contact_admin_select on pack_contact_messages
  for select using (
    'pack' in (select uc.company_id from user_companies uc
               where uc.user_id = auth.uid()
                 and uc.role = 'admin')
  );
