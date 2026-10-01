-- pack_contact_messages — contact-form submissions from pack_app
-- (TASK PACK-BACKEND-1). Repeats the pack_quotes INTENTIONAL posture:
-- RLS enabled with ZERO policies — no anon/authenticated role can read or
-- write a row directly; the ONLY writer is the `pack-contact` Edge Function
-- through its service_role client. The security advisor INFO
-- ("RLS enabled with no policies") is expected and accepted.
--
-- Admin reads (a messages console, like pack_quotes_admin_select) are a
-- SEPARATE future additive migration — never part of this one.

create table pack_contact_messages (
  id         uuid primary key default gen_random_uuid(),
  name       text        not null,
  email      text        not null,
  phone      text        not null,
  message    text        not null default '',
  ref        text        not null unique,
  created_at timestamptz not null default now()
);

alter table pack_contact_messages enable row level security;

-- Belt and braces on top of zero policies: pull the table privilege from
-- PUBLIC/anon outright. Row access remains RLS-gated for every other role.
revoke all on pack_contact_messages from public;
revoke all on pack_contact_messages from anon;
grant all on pack_contact_messages to service_role;

-- Reference generator: CT-<year>-<seq>. Sequence starts at 10000 so the
-- first real message is CT-<year>-10000 — parity with MockContactRepository
-- (mock _seq also starts at 10000, contact_repository.dart). The column
-- default composes the ref server-side; the Edge Function inserts and
-- selects it back, exactly like pack_quotes.reference.
create sequence pack_contact_ref_seq start 10000;

alter table pack_contact_messages
  alter column ref
  set default ('CT-' || to_char(now(), 'YYYY') || '-' || nextval('pack_contact_ref_seq')::text);

-- The function's service_role client needs USAGE on the sequence for the
-- column default's nextval() to run under that role (PUBLIC gets no
-- sequence privileges by default).
grant usage, select on sequence pack_contact_ref_seq to service_role;
