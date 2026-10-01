-- S-SEC #1b (2026-10-01): quotes_owner_read gains the missing COMPANY scope.
--
-- Finding (PM-verified): quotes_owner_read (20261004000000) qualified on
-- user_id = auth.uid() ALONE, while quotes.user_id is owner-attribution
-- data. Hardened qual = owner match AND the caller is a member
-- of the row's company — the exact membership subquery quotes_read
-- (20260930120000) already uses; user_companies is self-readable via
-- uc_read (user_id = auth.uid()), so the subquery resolves for the caller.
--
-- Shape: DROP IF EXISTS + CREATE (a policy is replaced, not amended). Both
-- policies stay PERMISSIVE SELECT, so reads are (quotes_read OR
-- quotes_owner_read) — an owner who is also a member sees their rows; a
-- forged owner row (user_id pointing outside the caller's companies) is no
-- longer readable.
--
-- Same migration carries the indexes the new qual + the pack admin consoles
-- need (additive, IF NOT EXISTS — introspected 2026-10-01: none of the four
-- exist live):
--   messages(company_id)       — messages_read / FK target lookups
--   quotes(user_id)            — quotes_owner_read
--   pack_quotes(created_at)            — admin console list (ordered desc)
--   pack_contact_messages(created_at)  — admin console list (ordered desc)
--
-- NOT YET APPLIED — apply only in a PM-approved live window.

drop policy if exists quotes_owner_read on public.quotes;

create policy quotes_owner_read on public.quotes
  for select
  using (
    user_id = auth.uid()
    and company_id in (
      select uc.company_id from user_companies uc where uc.user_id = auth.uid()
    )
  );

create index if not exists messages_company_idx on public.messages (company_id);
create index if not exists quotes_user_idx on public.quotes (user_id);
create index if not exists pack_quotes_created_idx on public.pack_quotes (created_at);
create index if not exists pack_contact_messages_created_idx
  on public.pack_contact_messages (created_at);
