-- Task 5.7 (2026-09-30): real Supabase Auth for the pack admin console.
--
-- Least privilege: admins of a company may SELECT that company's
-- pack_quotes rows. No INSERT/UPDATE/DELETE here — writes stay
-- service_role-only through the `pack-quote` Edge Function (unchanged),
-- and `pack-admin-quotes` (PIN) is retired separately.
--
-- ADDITIVE and safe to apply before any client ships: with zero matching
-- membership rows the policy simply matches nothing.

create policy pack_quotes_admin_select on pack_quotes
  for select using (
    company_id in (select uc.company_id from user_companies uc
                   where uc.user_id = auth.uid()
                     and uc.role = 'admin')
  );
