import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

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

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, idempotency-key, x-company-id",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const decodeJwtSub = (jwt: string): string | null => {
  try {
    const part = jwt.split(".")[1];
    const payload = JSON.parse(
      atob(part.replace(/-/g, "+").replace(/_/g, "/")),
    );
    return typeof payload.sub === "string" ? payload.sub : null;
  } catch {
    return null;
  }
};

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
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const idemKey = req.headers.get("idempotency-key") ?? "";
  if (!idemKey) return json({ error: "missing_idempotency_key" }, 400);

  const companyId = req.headers.get("x-company-id") ?? "";
  if (!companyId) return json({ error: "missing_company_id" }, 400);

  const auth = req.headers.get("authorization") ?? "";
  if (!auth.toLowerCase().startsWith("bearer ")) {
    return json({ error: "unauthorized" }, 401);
  }
  const sub = decodeJwtSub(auth.slice(7));
  if (!sub) return json({ error: "unauthorized" }, 401);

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
    return json({ error: "membership_check_failed" }, 500);
  }
  if (!mem) return json({ error: "not_a_member" }, 403);
  if (mem.role === "viewer") return json({ error: "viewer_denied" }, 403);

  const body = await req.json().catch(() => null);
  if (body === null || typeof body !== "object") {
    return json({ error: "invalid_json" }, 400);
  }
  if (body.type !== "create_quote") {
    return json({ error: "unsupported_type" }, 422);
  }

  // Payload validation — every 422 here is FINAL on the client (the payload
  // will never succeed on retry, so burning outbox attempts is wrong).
  if (typeof body.quote_id !== "string" || !UUID_RE.test(body.quote_id)) {
    return json({ error: "invalid_quote_id" }, 422);
  }
  if (body.company_id !== companyId) {
    return json({ error: "company_mismatch" }, 422);
  }
  if (body.tier !== "retail" && body.tier !== "wholesale") {
    return json({ error: "invalid_tier" }, 422);
  }
  if (typeof body.total !== "number" || !(body.total > 0)) {
    return json({ error: "invalid_total" }, 422);
  }
  if (!Array.isArray(body.lines) || body.lines.length === 0 ||
      !body.lines.every(validLine)) {
    return json({ error: "invalid_lines" }, 422);
  }

  const { data, error } = await supabase.rpc("push_create_quote", {
    p_company_id: companyId,
    p_payload: body,
  });
  if (error) {
    if (error.message.startsWith("unknown_product") ||
        error.message.includes("company_mismatch")) {
      return json({ error: error.message }, 422);
    }
    console.error("push_create_quote failed:", error.message);
    return json({ error: "push_failed" }, 500);
  }

  const row = Array.isArray(data) ? data[0] : data;
  if (!row?.server_id || row?.server_updated_at == null) {
    console.error("unexpected rpc shape:", JSON.stringify(data));
    return json({ error: "push_failed" }, 500);
  }
  return json(
    {
      server_id: String(row.server_id),
      server_updated_at: Number(row.server_updated_at),
    },
    200,
  );
});
