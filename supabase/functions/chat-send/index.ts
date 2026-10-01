import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { corsHeaders, json, rateLimit, readJsonWithLimit } from "../_shared/http.ts";

// chat-send: the CUSTOMER send path for group chat (TASK G4b-B).
//
// Why a function: customers have NO messages INSERT policy by design
// (20261003000006:275-278 — "G4b ships the customer path") and NO
// conversations INSERT policy (20261003000006:247-248). This function is
// the designated writer (schema header :42-43): it validates, then inserts
// with service_role — the pack_quotes intentional pattern. Every check the
// RLS layer would do is done HERE, because service_role bypasses RLS.
//
// Contract (POST, gateway verify_jwt=true):
//   headers: Authorization: Bearer <user JWT> (the platform verifies the
//            signature; SEC-03 below re-verifies the identity server-side)
//   body:    { conversation_id?: uuid,      // absent → thread bootstrap
//              body: string,                // 1..2000 chars after trim
//              client_message_id?: uuid }   // idempotency key (SHOULD be sent)
//   200:     { id, server_updated_at }
//            server_updated_at = messages.created_at (epoch-ms bigint,
//            20261003000006:86) under the sync-contract name — push_outbox_batch
//            precedent; messages is append-only, created_at IS its server clock.
//
// Error shapes (all { error: string }):
//   401 unauthorized                    — missing/invalid user JWT
//   403 not_a_member                    — thread missing or not owned/not staff
//   403 conversation_closed             — closed is terminal (schema :18-21);
//                                         a customer reply to a closed thread
//                                         would be invisible to the staff
//                                         queue (queued/assigned/admin), so it
//                                         fails closed instead of black-holing
//   422 invalid_request                 — honeypot filled (bot)
//   422 invalid_text                    — empty or > 2000 chars after trim
//                                         (stricter than the DB's 1..4000, :84)
//   422 invalid_conversation_id / invalid_client_message_id — not a uuid
//   400 invalid_json                    — unparseable/oversized body
//   429 rate_limited                    — 30 sends/min/IP + Retry-After
//   500 insert_failed / membership_check_failed — logged, fail-closed
//
// Membership predicate (mirrors conversations_read verbatim, :202-216):
// owner (conversations.customer_id = uid) OR staff (user_companies row
// user_id=uid, company_id='group', role in ('admin','manager') AND
// (status='queued' OR assigned_to=uid OR role='admin')).
//
// Thread bootstrap: with no conversation_id, the customer's latest non-closed
// thread is reused; if none exists one is created (status 'open', mode 'ai'
// defaults). KNOWN RACE (documented, accepted): two concurrent first-messages
// can create two threads — there is no unique constraint on the customer's
// active thread; the client always sends conversation_id after the first ack.
//
// Idempotency: client_message_id has a unique partial index (:91-92). A
// duplicate insert (23505) echoes the ORIGINAL row (200) — push_outbox_batch
// :36-40 precedent; a resend must never 409 an already-committed message.
//
// Sender display name is filled by the messages_fill_sender_name trigger
// (:100-127) — the function never trusts a client-supplied name.
// conversations.last_message_at is bumped post-insert (service_role is
// exempt from the guard trigger, :140-142); its failure fails the request
// (500) — retry is safe via the idempotency key.

const ALLOW_HEADERS = "authorization, x-client-info, apikey, content-type";
const ALLOW_METHODS = "POST, OPTIONS";

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface ConversationRow {
  id: string;
  company_id: string;
  status: string;
  customer_id: string;
  assigned_to: string | null;
}

const isStaffOn = (
  conv: ConversationRow,
  role: string | null,
  uid: string,
): boolean =>
  role === "admin" ||
  (role === "manager" &&
    (conv.status === "queued" || conv.assigned_to === uid));

const isMember = (conv: ConversationRow, role: string | null, uid: string) =>
  conv.customer_id === uid || isStaffOn(conv, role, uid);

Deno.serve(async (req: Request) => {
  const cors = corsHeaders(req, ALLOW_HEADERS, ALLOW_METHODS);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(cors, { error: "method_not_allowed" }, 405);

  const retryAfter = await rateLimit(req, "chat-send", 30, 60_000);
  if (retryAfter !== null) {
    return new Response(JSON.stringify({ error: "rate_limited" }), {
      status: 429,
      headers: {
        ...cors,
        "Content-Type": "application/json",
        "Retry-After": String(retryAfter),
      },
    });
  }

  const auth = req.headers.get("authorization") ?? "";
  if (!auth.toLowerCase().startsWith("bearer ")) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const jwt = auth.slice(7).trim();
  if (!jwt) return json(cors, { error: "unauthorized" }, 401);

  // SEC-03: verify the JWT against the Auth server — the gateway check alone
  // would also accept the anon/publishable key, which is not a user.
  const anon = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );
  const { data: userData, error: userErr } = await anon.auth.getUser(jwt);
  if (userErr || !userData.user) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const uid = userData.user.id;

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const parsed = await readJsonWithLimit(req, 16 * 1024);
  if (!parsed.ok || parsed.value === null || typeof parsed.value !== "object") {
    return json(cors, { error: "invalid_json" }, 400);
  }
  const body = parsed.value as Record<string, unknown>;

  // Honeypot: the Flutter client never sends this field (pack-quote parity).
  if (typeof body.website === "string" && body.website.trim() !== "") {
    return json(cors, { error: "invalid_request" }, 422);
  }

  // Message text: non-empty, ≤2000 after trim — REJECTED, never truncated
  // (silently altering the customer's words is worse than a 422).
  const text = typeof body.body === "string" ? body.body.trim() : "";
  if (text === "" || text.length > 2000) {
    return json(cors, { error: "invalid_text" }, 422);
  }

  const rawConv = typeof body.conversation_id === "string"
    ? body.conversation_id.trim()
    : "";
  if (rawConv !== "" && !UUID_RE.test(rawConv)) {
    return json(cors, { error: "invalid_conversation_id" }, 422);
  }
  const rawCmi = typeof body.client_message_id === "string"
    ? body.client_message_id.trim()
    : "";
  if (rawCmi !== "" && !UUID_RE.test(rawCmi)) {
    return json(cors, { error: "invalid_client_message_id" }, 422);
  }
  const clientMessageId = rawCmi === "" ? null : rawCmi;

  // ── Resolve the thread (staff role read ONCE; user_companies is the ONLY
  // membership source — multitenancy.md §4, schema :192-196).
  let role: string | null = null;
  const needRole = rawConv !== "";
  if (needRole) {
    const { data: mem, error: memErr } = await supabase
      .from("user_companies")
      .select("role")
      .eq("user_id", uid)
      .eq("company_id", "group")
      .maybeSingle();
    if (memErr) {
      console.error("membership lookup failed:", memErr.message);
      return json(cors, { error: "membership_check_failed" }, 500);
    }
    role = typeof mem?.role === "string" ? mem.role : null;
  }

  let conversation: ConversationRow | null = null;
  if (rawConv !== "") {
    const { data, error } = await supabase
      .from("conversations")
      .select("id, company_id, status, customer_id, assigned_to")
      .eq("id", rawConv)
      .maybeSingle();
    if (error) {
      console.error("conversation lookup failed:", error.message);
      return json(cors, { error: "membership_check_failed" }, 500);
    }
    conversation = (data as ConversationRow | null) ?? null;
    if (
      conversation === null || conversation.status === "closed" ||
      !isMember(conversation, role, uid)
    ) {
      // Missing and foreign threads are indistinguishable on purpose —
      // no existence oracle for probing.
      return json(
        cors,
        { error: conversation?.status === "closed" ? "conversation_closed" : "not_a_member" },
        403,
      );
    }
  } else {
    // Thread bootstrap (customers only — staff always names a thread).
    const { data, error } = await supabase
      .from("conversations")
      .select("id, company_id, status, customer_id, assigned_to")
      .eq("customer_id", uid)
      .neq("status", "closed")
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (error) {
      console.error("thread lookup failed:", error.message);
      return json(cors, { error: "membership_check_failed" }, 500);
    }
    conversation = (data as ConversationRow | null) ?? null;
    if (conversation === null) {
      const { data: created, error: createErr } = await supabase
        .from("conversations")
        .insert({ customer_id: uid })
        .select("id, company_id, status, customer_id, assigned_to")
        .single();
      if (createErr || created === null) {
        console.error("conversation create failed:", createErr?.message);
        return json(cors, { error: "insert_failed" }, 500);
      }
      conversation = created as ConversationRow;
    }
  }
  const conversationId = conversation.id;

  // ── service_role insert — sender_name comes from the DB trigger.
  const { data: inserted, error: insertErr } = await supabase
    .from("messages")
    .insert({
      conversation_id: conversationId,
      company_id: conversation.company_id,
      sender_id: uid,
      sender_role: "customer",
      body: text,
      client_message_id: clientMessageId,
    })
    .select("id, created_at")
    .single();

  if (insertErr) {
    // Duplicate resend → echo the ORIGINAL row (never 409 a committed op).
    const code = (insertErr as { code?: string }).code ?? "";
    if (code === "23505" || insertErr.message.includes("duplicate key")) {
      const { data: existing } = await supabase
        .from("messages")
        .select("id, created_at")
        .eq("conversation_id", conversationId)
        .eq("sender_id", uid)
        .eq("client_message_id", clientMessageId!)
        .maybeSingle();
      if (existing) {
        return json(
          cors,
          { id: existing.id, server_updated_at: Number(existing.created_at) },
          200,
        );
      }
    }
    console.error("messages insert failed:", insertErr.message);
    return json(cors, { error: "insert_failed" }, 500);
  }

  const row = inserted as { id: string; created_at: number | string };

  // Inbox hygiene: keep the thread's last_message_at on the server clock.
  const { error: bumpErr } = await supabase
    .from("conversations")
    .update({ last_message_at: Number(row.created_at) })
    .eq("id", conversationId);
  if (bumpErr) {
    console.error("last_message_at bump failed:", bumpErr.message);
    return json(cors, { error: "insert_failed" }, 500);
  }

  return json(cors, { id: row.id, server_updated_at: Number(row.created_at) }, 200);
});
