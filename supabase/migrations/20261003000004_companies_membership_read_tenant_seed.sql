-- TASK 25 (2026-09-30) — PM-approved:
-- (1) TIGHTEN companies_read from "any authenticated user" to membership scope
--     (TASK 24 audit: ZERO readers of `companies` anywhere — no app, no edge
--     function, no RPC — so the scope change breaks nothing today).
-- (2) Close tenant-seed drift: the 'pack' row was dashboard-inserted out-of-band
--     and existed in NO migration — a fresh replay of repo migrations would
--     leave pack_app without its tenant. Seeded idempotently here.

-- (a) companies_read → membership-scoped (TASK 24 draft, verbatim).
--     user_companies is the ONLY membership source (multitenancy.md §4);
--     same subquery shape as every other read policy in this schema.
drop policy if exists companies_read on public.companies;
create policy companies_read on public.companies
  for select using (
    id in (select company_id from public.user_companies where user_id = auth.uid())
  );

-- (b) Tenant seed — idempotent. Values VERBATIM from the live row (pre-DDL dump
--     data.sql: ('pack', 'Al Adawy Pack', 'pack')) — dashboard casing preserved,
--     not "corrected".
insert into public.companies (id, name, slug)
values ('pack', 'Al Adawy Pack', 'pack')
on conflict (id) do nothing;
