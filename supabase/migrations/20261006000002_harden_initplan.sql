-- DB-HARDEN (2026-10-02): initplan optimization for the 14 FLAGged policies
-- (VERIFY advisors: auth.uid() called PER-ROW instead of once per statement).
--
-- Change: every bare `auth.uid()` inside a policy expression is wrapped as
-- `(select auth.uid())` — a scalar subquery evaluated ONCE (initplan) instead
-- of per row. Semantics are IDENTICAL (same uuid-or-NULL value; NULL
-- comparisons behave the same) — the standard Supabase-recommended shape.
--
-- Method: DROP POLICY IF EXISTS + CREATE POLICY with each definition VERBATIM
-- from the final effective repo state, except the initplan wrap. Triple-checked
-- against live pg_policies 2026-10-02 (SELECT-only): all 14 live definitions
-- match the repo-final state byte-for-byte (modulo Postgres normalization) —
-- ZERO drift. All policies stay PERMISSIVE, roles = {public} (CREATE default),
-- cmd unchanged.
--
-- The 14 policies (23 wrapped call-sites) and their defining migrations:
--   companies    companies_read             20261003000004 (1 call)
--   user_companies uc_read                  20260929000000 (1)
--   products     products_read              20260929000000 (1)
--   quotes       quotes_read                20260929000000 (1)
--   quotes       quotes_delete              20260930072604 (1)
--   quotes       quotes_owner_read          20261005000000 (2)
--   quote_items  quote_items_read           20260929000000 (1)
--   quote_items  quote_items_delete         20260930072604 (1)
--   pack_quotes  pack_quotes_admin_select   20261005000001 (1)
--   pack_contact_messages pack_contact_admin_select 20261003130000 (1)
--   conversations conversations_read        20261003000006 (3)
--   conversations conversations_staff_update 20261003000006 (4: using+with check)
--   messages     messages_read              20261003000006 (3)
--   messages     messages_staff_insert      20261003000006 (2)
--
-- OUT OF SCOPE (unchanged): conversations_guard_update / messages_fill_sender_name
-- (trigger FUNCTIONS, not policies — advisors do not flag them here);
-- quotes/quote_items permissive-OR read posture (intentional).
--
-- Down-note: re-create each policy WITHOUT the (select ...) wrap
-- (verbatim from the defining migrations listed above).
--
-- NOT YET APPLIED — apply only in a PM-approved live window.

-- ── companies ─────────────────────────────────────────────────────────────
drop policy if exists companies_read on public.companies;
create policy companies_read on public.companies
  for select using (
    id in (select company_id from public.user_companies where user_id = (select auth.uid()))
  );

-- ── user_companies ────────────────────────────────────────────────────────
drop policy if exists uc_read on public.user_companies;
create policy uc_read on public.user_companies
  for select using (user_id = (select auth.uid()));

-- ── products ──────────────────────────────────────────────────────────────
drop policy if exists products_read on public.products;
create policy products_read on public.products
  for select using (
    company_id in (select company_id from public.user_companies where user_id = (select auth.uid()))
  );

-- ── quotes ────────────────────────────────────────────────────────────────
drop policy if exists quotes_read on public.quotes;
create policy quotes_read on public.quotes
  for select using (
    company_id in (select company_id from public.user_companies where user_id = (select auth.uid()))
  );

drop policy if exists quotes_delete on public.quotes;
create policy quotes_delete on public.quotes
  for delete using (
    company_id in (select company_id from public.user_companies where user_id = (select auth.uid()) and role = 'admin')
  );

drop policy if exists quotes_owner_read on public.quotes;
create policy quotes_owner_read on public.quotes
  for select
  using (
    user_id = (select auth.uid())
    and company_id in (
      select uc.company_id from user_companies uc where uc.user_id = (select auth.uid())
    )
  );

-- ── quote_items ───────────────────────────────────────────────────────────
drop policy if exists quote_items_read on public.quote_items;
create policy quote_items_read on public.quote_items
  for select using (
    company_id in (select company_id from public.user_companies where user_id = (select auth.uid()))
  );

drop policy if exists quote_items_delete on public.quote_items;
create policy quote_items_delete on public.quote_items
  for delete using (
    company_id in (select company_id from public.user_companies where user_id = (select auth.uid()) and role = 'admin')
  );

-- ── pack_quotes ───────────────────────────────────────────────────────────
drop policy if exists pack_quotes_admin_select on public.pack_quotes;
create policy pack_quotes_admin_select on public.pack_quotes
  for select
  using (
    company_id in (
      select uc.company_id
      from user_companies uc
      where uc.user_id = (select auth.uid()) and uc.role = 'admin'
    )
  );

-- ── pack_contact_messages ─────────────────────────────────────────────────
drop policy if exists pack_contact_admin_select on public.pack_contact_messages;
create policy pack_contact_admin_select on public.pack_contact_messages
  for select using (
    'pack' in (select uc.company_id from user_companies uc
               where uc.user_id = (select auth.uid())
                 and uc.role = 'admin')
  );

-- ── conversations ─────────────────────────────────────────────────────────
drop policy if exists conversations_read on public.conversations;
create policy conversations_read on public.conversations
  for select using (
    customer_id = (select auth.uid())
    or exists (
      select 1 from public.user_companies uc
      where uc.user_id = (select auth.uid())
        and uc.company_id = 'group'
        and uc.role in ('admin','manager')
        and (
          status = 'queued'
          or assigned_to = (select auth.uid())
          or uc.role = 'admin'
        )
    )
  );

drop policy if exists conversations_staff_update on public.conversations;
create policy conversations_staff_update on public.conversations
  for update using (
    exists (
      select 1 from public.user_companies uc
      where uc.user_id = (select auth.uid())
        and uc.company_id = 'group'
        and uc.role in ('admin','manager')
        and (
          status = 'queued'
          or assigned_to = (select auth.uid())
          or uc.role = 'admin'
        )
    )
  ) with check (
    exists (
      select 1 from public.user_companies uc
      where uc.user_id = (select auth.uid())
        and uc.company_id = 'group'
        and uc.role in ('admin','manager')
        and (
          status = 'queued'
          or assigned_to = (select auth.uid())
          or uc.role = 'admin'
        )
    )
  );

-- ── messages ──────────────────────────────────────────────────────────────
drop policy if exists messages_read on public.messages;
create policy messages_read on public.messages
  for select using (
    exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (
          c.customer_id = (select auth.uid())
          or exists (
            select 1 from public.user_companies uc
            where uc.user_id = (select auth.uid())
              and uc.company_id = 'group'
              and uc.role in ('admin','manager')
              and (
                c.status = 'queued'
                or c.assigned_to = (select auth.uid())
                or uc.role = 'admin'
              )
          )
        )
    )
  );

drop policy if exists messages_staff_insert on public.messages;
create policy messages_staff_insert on public.messages
  for insert with check (
    sender_id = (select auth.uid())
    and sender_role = 'staff'
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and c.assigned_to = (select auth.uid())
        and c.mode = 'human'
    )
  );
