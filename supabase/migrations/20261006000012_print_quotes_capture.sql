-- print_quotes — print-app quote submissions from the `print-quote` Edge
-- Function (PRINT-BACKEND wave B). Verbatim structural mirror of the
-- pack_quotes capture posture (20261005000001), with print's payload v1:
--   + from_product, custom_size (spec fields, design ruling 5)
--   - country/layers/shape/material/extras (not in PrintQuoteSpec)
-- Reference prefix PT-<year>-<seq> — mock parity (design ruling 6).
--
-- POSTURE (intentional, repeats pack_quotes + pack_contact_messages):
-- RLS enabled, ZERO write policies — no anon/authenticated role can read
-- or write a row directly; the ONLY writer is the `print-quote` Edge
-- Function through its service_role client. The security advisor INFO
-- ("RLS enabled with no policies") is expected and accepted.
-- Admin reads ship here (print_quotes_admin_select, initplan-wrapped —
-- the post-harden canonical shape) so Wave E (print admin console) needs
-- no schema change.
--
-- Tenant seed: companies row ('print') — same-file precedent
-- 20261003000004. Blast radius on existing objects = this one INSERT row.
--
-- DUMP DEVIATION (window 2026-10-04): Docker daemon down → full
-- `supabase db dump` unavailable. Compensating controls: migration is
-- additive-only on NEW objects + one idempotent companies INSERT;
-- pre-window companies rows captured in the window report; full dump to
-- be re-run when Docker next runs.
--
-- APPLIED 2026-10-04 (delegated PM-approved window): supabase_apply_migration
-- MCP; live-verified columns/policy(initplan)/indexes/RLS/seed/seq head.
-- Probes: GET 405, POST-noauth 401, empty 422 missing_name, honeypot 422,
-- valid 201 PT-2026-10000 (row + ref verified live, test row deleted clean).

insert into public.companies (id, name, slug)
values ('print', 'Al Adawy Print', 'print')
on conflict (id) do nothing;

create sequence print_quote_ref_seq
  as bigint
  start with 10000
  increment by 1
  no minvalue
  no maxvalue
  cache 1;

create table public.print_quotes (
  id uuid not null default gen_random_uuid(),
  company_id text not null default 'print',
  reference text not null default ((
    (('PT-'::text || to_char(now(), 'YYYY'::text)) || '-'::text) ||
    (nextval('print_quote_ref_seq'::regclass))::text
  )),
  from_product text not null default '',
  paper text not null default '',
  size text not null default '',
  custom_size text not null default '',
  finish text not null default '',
  quantity text not null default '',
  first_name text not null,
  last_name text not null,
  company text not null default '',
  email text not null,
  phone text not null,
  notes text not null default '',
  created_at bigint not null default
    ((extract(epoch from now()) * (1000)::numeric))::bigint,
  constraint print_quotes_pkey primary key (id),
  constraint print_quotes_reference_key unique (reference),
  constraint print_quotes_company_id_fkey
    foreign key (company_id) references public.companies (id)
);

alter table public.print_quotes enable row level security;

-- Belt and braces on top of zero write policies: pull the table privilege
-- from PUBLIC/anon outright (pack_contact_messages precedent).
revoke all on public.print_quotes from public;
revoke all on public.print_quotes from anon;
grant all on public.print_quotes to service_role;

-- Admin reads — verbatim structural copy of the LIVE (post-harden)
-- pack_quotes_admin_select qual, with the (select auth.uid()) initplan
-- wrap: a membership row on 'print' specifically opens reads; a pack
-- admin sees nothing.
create policy print_quotes_admin_select on public.print_quotes
  for select
  using (
    company_id in (
      select uc.company_id
      from user_companies uc
      where uc.user_id = (select auth.uid()) and uc.role = 'admin'
    )
  );

create index print_quotes_company_idx on public.print_quotes (company_id);
create index print_quotes_created_idx on public.print_quotes (created_at);

-- The function's service_role client needs USAGE on the sequence for the
-- column default's nextval() to run under that role (pack_contact
-- precedent — PUBLIC gets no sequence privileges by default).
grant usage, select on sequence print_quote_ref_seq to service_role;
