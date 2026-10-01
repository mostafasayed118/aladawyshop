-- TASK G4a-FK (2026-10-01, PM-approved) — additive follow-up to
-- 20261003000006: messages.company_id gains the missing FK to companies(id).
-- The G4a migration defaulted company_id to 'group' but declared no FK;
-- this closes the gap (company_id everywhere — multitenancy.md §4).
-- Tables are empty live; pure additive DDL, no repair dance.

alter table public.messages
  add constraint messages_company_id_fkey
  foreign key (company_id) references public.companies(id);
