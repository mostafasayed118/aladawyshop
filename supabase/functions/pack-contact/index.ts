import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { corsHeaders, json, rateLimit, readJsonWithLimit } from "../_shared/http.ts";

// pack-contact: guest contact-form submissions from the pack_app contact
// screen (TASK PACK-BACKEND-2). Repeats the pack-quote pattern: the gateway
// (verify_jwt=true) requires a valid JWT — the app sends its publishable
// key as Bearer. The row write goes through the service_role client so
// pack_contact_messages stays locked (RLS on, ZERO policies — the
// `ref` column default composes CT-<year>-<seq> via pack_contact_ref_seq,
// mirroring pack_quotes.reference).
//
// Validation is MOCK-PARITY by design: exactly the ContactState.canSubmit
// rules in contact_cubit.dart (name non-empty after trim, email contains
// '@', phone at least 6 chars). No stricter server-side bar than the
// client's own gate — no submission the mock accepts can be rejected here.
// Length caps below only truncate oversized input (pack-quote str() style).
//
// Fails closed: no ADMIN_PIN-style fallback anywhere. The service_role env
// is platform-injected; if anything is missing the insert fails -> 500,
// never a degraded or unauthenticated write path.

const ALLOW_HEADERS = "authorization, x-client-info, apikey, content-type";
const ALLOW_METHODS = "POST, OPTIONS";

const str = (v: unknown, max: number) =>
  typeof v === "string" ? v.trim().slice(0, max) : "";

Deno.serve(async (req: Request) => {
  const cors = corsHeaders(req, ALLOW_HEADERS, ALLOW_METHODS);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(cors, { error: "method_not_allowed" }, 405);

  // Guest PII sink — same 5/hour per-IP budget as pack-quote (fail-closed).
  const retryAfter = await rateLimit(req, "pack-contact", 5, 60 * 60_000);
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

  const parsed = await readJsonWithLimit(req, 16 * 1024);
  if (!parsed.ok || parsed.value === null || typeof parsed.value !== "object") {
    return json(cors, { error: "invalid_json" }, 400);
  }
  const body = parsed.value as Record<string, unknown>;

  // Honeypot: the app never sends this field.
  if (typeof body.website === "string" && body.website.trim() !== "") {
    return json(cors, { error: "invalid_request" }, 422);
  }

  const name = str(body.name, 120);
  const email = str(body.email, 254);
  const phone = str(body.phone, 32);
  const message = str(body.message, 2000);

  // Mirror ContactState.canSubmit (contact_cubit.dart) — mock parity.
  if (!name) return json(cors, { error: "missing_name" }, 422);
  if (!email.includes("@")) return json(cors, { error: "invalid_email" }, 422);
  if (phone.length < 6) return json(cors, { error: "invalid_phone" }, 422);

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data, error } = await supabase
    .from("pack_contact_messages")
    .insert({ name, email, phone, message })
    .select("ref")
    .single();

  if (error) {
    console.error("pack_contact_messages insert failed:", error.message);
    return json(cors, { error: "insert_failed" }, 500);
  }

  return json(cors, { ref: data.ref }, 200);
});
