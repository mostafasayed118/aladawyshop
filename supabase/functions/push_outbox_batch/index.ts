import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { corsHeaders, json, rateLimit, readJsonWithLimit } from "../_shared/http.ts";

// push_outbox_batch: the write target for the sync outbox (sync-design §6).
// Contract with DioSyncTransport (adawy_core):
//   headers: Authorization: Bearer <user JWT> (gateway verify_jwt=true),
//            X-Company-ID: <company_id>, Idempotency-Key: <outbox row key>
//   body:    the outbox row payload — { type: 'create_quote', quote_id, ... }
//   2xx:     { server_id: string, server_updated_at: number }
// Failure classes (the client maps them): 408/429/5xx/no-status = retryable;
// other 4xx = final. A 2xx with an unreadable body is final too, so the
// success shape below is EXACTLY what the transport parses.
//
// Idempotency: one Idempotency-Key = ONE operation. The key's outbox payload
// is immutable, so a resend with the same key carries the same quote_id;
// `quotes.id` (the client PK, race-free inside push_create_quote) dedupes
// and the caller gets 200 + the ORIGINAL row — never 409 (a 409 would mark
// an already-committed operation as terminally failed on the client).
//
// Routing: `type` picks the operation. Only create_quote exists today;
// future ops (update_quote, delete_quote, ...) join as new branches.
//
// Hardening (remediation 1.1 + 1.3, SEC-03/SEC-06/SEC-10; TASK 2 P1 + BUG):
// - The user id is VERIFIED via `auth.getUser(jwt)` against the Auth server —
//   the old raw-base64 `decodeJwtSub` accepted any self-signed token shape.
// - CORS origins are pinned in `_shared/http.ts` (no more `*`).
// - Body is capped at 64 KB before parsing.
// - Per-IP rate limit: 30 pushes / hour -> 429 + Retry-After (same helper as
//   pack-quote, higher limit because callers are authenticated sync clients).
// - RPC validation errors (incl. `invalid_lines`) answer 422 FINAL — a 500
//   would burn 10 outbox retries on a payload that can never succeed.

const ALLOW_HEADERS =
  "authorization, x-client-info, apikey, content-type, idempotency-key, x-company-id";
const ALLOW_METHODS = "POST, OPTIONS";

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface Line {
  code: string;
  qty: number;
  price: number;
}

const validLine = (l: unknown): l is Line =>
  !!l && typeof l === "object" &&
  typeof (l as Line).code === "string" && (l as Line).code.trim() !== "" &&
  Number.isInteger((l as Line).qty) && (l as Line).qty > 0 &&
  typeof (l as Line).price === "number" && (l as Line).price > 0;

Deno.serve(async (req: Request) => {
  const cors = corsHeaders(req, ALLOW_HEADERS, ALLOW_METHODS);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(cors, { error: "method_not_allowed" }, 405);

  const retryAfter = await rateLimit(req, "push-outbox-batch", 30, 60 * 60_000);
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

  const idemKey = req.headers.get("idempotency-key") ?? "";
  if (!idemKey) return json(cors, { error: "missing_idempotency_key" }, 400);

  const companyId = req.headers.get("x-company-id") ?? "";
  if (!companyId) return json(cors, { error: "missing_company_id" }, 400);

  const auth = req.headers.get("authorization") ?? "";
  if (!auth.toLowerCase().startsWith("bearer ")) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const jwt = auth.slice(7).trim();
  if (!jwt) return json(cors, { error: "unauthorized" }, 401);

  // SEC-03: verify the JWT against the Auth server. A forged `sub` can no
  // longer reach the membership check below.
  const anon = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );
  const { data: userData, error: userErr } = await anon.auth.getUser(jwt);
  if (userErr || !userData.user) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const sub = userData.user.id;

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Membership + role mirror the RLS quotes_insert policy exactly
  // (admin/manager/worker; viewer denied) — the service_role client bypasses
  // RLS, so the check the policies would do is done HERE.
  const { data: mem, error: memErr } = await supabase
    .from("user_companies")
    .select("role")
    .eq("user_id", sub)
    .eq("company_id", companyId)
    .maybeSingle();
  if (memErr) {
    console.error("membership lookup failed:", memErr.message);
    return json(cors, { error: "membership_check_failed" }, 500);
  }
  if (!mem) return json(cors, { error: "not_a_member" }, 403);
  if (mem.role === "viewer") return json(cors, { error: "viewer_denied" }, 403);

  const raw = await req.text().catch(() => null);
  const parsed = raw === null ? { ok: false as const } : readJsonWithLimit(raw, 64 * 1024);
  if (!parsed.ok || parsed.value === null || typeof parsed.value !== "object") {
    return json(cors, { error: "invalid_json" }, 400);
  }
  const body = parsed.value as Record<string, unknown>;
  if (body.type !== "create_quote") {
    return json(cors, { error: "unsupported_type" }, 422);
  }

  // Payload validation — every 422 here is FINAL on the client (the payload
  // will never succeed on retry, so burning outbox attempts is wrong).
  if (typeof body.quote_id !== "string" || !UUID_RE.test(body.quote_id)) {
    return json(cors, { error: "invalid_quote_id" }, 422);
  }
  if (body.company_id !== companyId) {
    return json(cors, { error: "company_mismatch" }, 422);
  }
  if (body.tier !== "retail" && body.tier !== "wholesale") {
    return json(cors, { error: "invalid_tier" }, 422);
  }
  if (typeof body.total !== "number" || !(body.total > 0)) {
    return json(cors, { error: "invalid_total" }, 422);
  }
  if (!Array.isArray(body.lines) || body.lines.length === 0 ||
      !body.lines.every(validLine)) {
    return json(cors, { error: "invalid_lines" }, 422);
  }

  const { data, error } = await supabase.rpc("push_create_quote", {
    p_company_id: companyId,
    p_payload: body,
  });
  if (error) {
    // Every raise inside push_create_quote is a validation verdict
    // (company_mismatch / invalid_lines / unknown_product:* / not_a_member):
    // 422 FINAL, never 500 — a 500 would retry a doomed payload 10x.
    if (
      error.message.startsWith("unknown_product") ||
      error.message.includes("company_mismatch") ||
      error.message.includes("not_a_member") ||
      error.message.includes("invalid_lines")
    ) {
      return json(cors, { error: error.message }, 422);
    }
    console.error("push_create_quote failed:", error.message);
    return json(cors, { error: "push_failed" }, 500);
  }

  const row = Array.isArray(data) ? data[0] : data;
  if (!row?.server_id || row?.server_updated_at == null) {
    console.error("unexpected rpc shape:", JSON.stringify(data));
    return json(cors, { error: "push_failed" }, 500);
  }
  return json(cors,
    {
      server_id: String(row.server_id),
      server_updated_at: Number(row.server_updated_at),
    },
    200,
  );
});
