-- S-SEC #3a (2026-10-01): IDEMPOTENT CAPTURE of pack_quotes exactly as it
-- stands LIVE today. A fresh replay currently creates this table NOWHERE —
-- it was born out-of-band (dashboard era) and only 20260930150000 touched
-- it (policy). This migration converges fresh replays and the existing DB
-- WITHOUT changing live behavior: IF NOT EXISTS DDL + DROP IF EXISTS /
-- CREATE of the IDENTICAL policy.
--
-- Introspected live 2026-10-01 (read-only):
--   columns/defaults  = information_schema.columns
--   constraints       = pg_constraint  (pkey, unique(reference), FK companies)
--   RLS flags         = pg_class       (relrowsecurity=true, FORCE=false)
--   policy            = pg_policies    (pack_quotes_admin_select, SELECT)
--   sequence          = pg_sequences   (pack_quote_ref_seq, start 10000)
--   triggers          = pg_trigger     (NONE — ref is a column default)
--   grants            = schema default privileges (anon/authenticated/
--                       service_role) — nothing custom to capture; a fresh
--                       CREATE TABLE inherits the same defaults.
-- Live behavior is UNCHANGED on the existing DB: the table/sequence/policy
-- all exist, so every statement below is a no-op except the byte-equivalent
-- policy re-CREATE.
--
-- NOT YET APPLIED — apply only in a PM-approved live window.

create sequence if not exists pack_quote_ref_seq
  as bigint
  start with 10000
  increment by 1
  no minvalue
  no maxvalue
  cache 1;

create table if not exists public.pack_quotes (
  id uuid not null default gen_random_uuid(),
  company_id text not null default 'pack',
  reference text not null default ((
    (('PK-'::text || to_char(now(), 'YYYY'::text)) || '-'::text) ||
    (nextval('pack_quote_ref_seq'::regclass))::text
  )),
  product text not null default '',
  layers text not null default '',
  shape text not null default '',
  size text not null default '',
  material text not null default '',
  finish text not null default '',
  extras jsonb not null default '[]'::jsonb,
  quantity text not null default '',
  first_name text not null,
  last_name text not null,
  company text not null default '',
  country text not null default '',
  email text not null,
  phone text not null,
  notes text not null default '',
  created_at bigint not null default
    ((extract(epoch from now()) * (1000)::numeric))::bigint,
  constraint pack_quotes_pkey primary key (id),
  constraint pack_quotes_reference_key unique (reference),
  constraint pack_quotes_company_id_fkey
    foreign key (company_id) references public.companies (id)
);

alter table public.pack_quotes enable row level security;

drop policy if exists pack_quotes_admin_select on public.pack_quotes;

create policy pack_quotes_admin_select on public.pack_quotes
  for select
  using (
    company_id in (
      select uc.company_id
      from user_companies uc
      where uc.user_id = auth.uid() and uc.role = 'admin'
    )
  );
