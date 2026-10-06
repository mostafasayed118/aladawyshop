-- TASK NOTIF 2A2 (2026-10-06): pack/print/chat notification producers —
-- three more server-side writers for public.notifications (live since
-- 20261006072437, proven end-to-end by NOTIF 2A1's shop triggers).
--
-- ADDITIVE ONLY: three SECURITY DEFINER trigger functions + three triggers.
-- No ALTER of any table, no new RLS policies (definer writes; reads already
-- covered by notifications_read), no publication change (notifications is
-- already a supabase_realtime member), no backfill, no edge-function change
-- (triggers are path-agnostic — pack-quote/print-quote/chat-send functions
-- stay untouched).
--
-- Design (owner-ratified NOTIF 2A2):
--   1. pack_quote_submitted — AFTER INSERT on pack_quotes (no WHEN guard:
--      every row is a fresh guest submission; no user_id, guest flow):
--      one row per pack admin (user_companies role='admin',
--      company_id = NEW.company_id). Payload keys match the shop tile
--      convention (notifications_page.dart: ref/customer) + contact:
--        quote_id = pack_quotes.id (deep link to the row)
--        ref      = pack_quotes.reference (PK-<year>-<seq>)
--        customer = first_name || ' ' || last_name
--        contact  = email (guest PII only as far as the tile needs)
--   2. print_quote_submitted — identical shape on print_quotes
--      (ref = PT-<year>-<seq> reference, same payload keys).
--   3. chat_message — AFTER INSERT on messages
--      WHEN (NEW.sender_role IN ('staff','ai')): ONE row for the parent
--      conversation's customer (lookup conversations.customer_id by
--      NEW.conversation_id; SKIPPED when the parent row is missing or its
--      customer_id is NULL — never fail the message insert),
--      company_id = NEW.company_id, payload = REFERENCE ONLY
--      (conversation_id / sender_name / sender_role — NO body text:
--      no message duplication into a second table; the 2B client loads
--      the thread). customer/system senders produce nothing: customer
--      messages have no staff recipient roster/center yet (DISCLOSED —
--      staff center rides 2B); system rows are automation noise.
--
-- Hardening (2A1 precedent): each function SETs search_path to 'public'
-- and is REVOKEd from public/anon/authenticated — not an RPC surface;
-- trigger invocation does not need EXECUTE privileges.
--
-- APPLIED/PENDING tombstone: APPLIED 2026-10-06 via linked `db push`
-- (NOTIF 2A2 live window; dump-first protocol, behavioral probes green,
-- test rows deleted, 0 remaining).

-- §1 pack -------------------------------------------------------------------
create or replace function public.notify_pack_quote_submitted()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
begin
  insert into public.notifications (company_id, user_id, type, payload)
  select new.company_id, uc.user_id, 'pack_quote_submitted',
         jsonb_build_object(
           'quote_id', new.id,
           'ref', new.reference,
           'customer', nullif(trim(new.first_name || ' ' || new.last_name), ''),
           'contact', new.email)
    from user_companies uc
   where uc.company_id = new.company_id
     and uc.role = 'admin';
  return new;
end;
$$;

revoke all on function public.notify_pack_quote_submitted()
  from public, anon, authenticated;

create trigger pack_quotes_notify_submitted
  after insert on public.pack_quotes
  for each row
  execute function public.notify_pack_quote_submitted();

-- §2 print ------------------------------------------------------------------
create or replace function public.notify_print_quote_submitted()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
begin
  insert into public.notifications (company_id, user_id, type, payload)
  select new.company_id, uc.user_id, 'print_quote_submitted',
         jsonb_build_object(
           'quote_id', new.id,
           'ref', new.reference,
           'customer', nullif(trim(new.first_name || ' ' || new.last_name), ''),
           'contact', new.email)
    from user_companies uc
   where uc.company_id = new.company_id
     and uc.role = 'admin';
  return new;
end;
$$;

revoke all on function public.notify_print_quote_submitted()
  from public, anon, authenticated;

create trigger print_quotes_notify_submitted
  after insert on public.print_quotes
  for each row
  execute function public.notify_print_quote_submitted();

-- §3 chat -------------------------------------------------------------------
create or replace function public.notify_chat_message()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $$
declare
  v_customer_id uuid;
begin
  if new.sender_role not in ('staff', 'ai') then
    return new;
  end if;

  select c.customer_id into v_customer_id
    from conversations c
   where c.id = new.conversation_id;

  if v_customer_id is null then
    return new;
  end if;

  insert into public.notifications (company_id, user_id, type, payload)
  values (new.company_id, v_customer_id, 'chat_message',
          jsonb_build_object(
            'conversation_id', new.conversation_id,
            'sender_name', new.sender_name,
            'sender_role', new.sender_role));
  return new;
end;
$$;

revoke all on function public.notify_chat_message()
  from public, anon, authenticated;

create trigger messages_notify_chat
  after insert on public.messages
  for each row
  when (new.sender_role in ('staff', 'ai'))
  execute function public.notify_chat_message();
