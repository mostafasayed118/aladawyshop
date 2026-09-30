import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { corsHeaders, json, rateLimit, readJsonWithLimit } from "../_shared/http.ts";

// pack-quote: guest quote submissions from the Al Adawy Pack bag builder.
// Gateway (verify_jwt=true) requires a valid JWT — the app sends its
// publishable key as Bearer. Row writes go through the service role so the
// pack_quotes table stays locked (RLS on, zero anon policies).
//
// Hardening (remediation 1.6, SEC-08/SEC-11):
// - Per-IP rate limit: 5 submissions / hour -> 429 (guest PII sink).
// - Body capped at 16 KB before parsing.
// - Every string capped; extras must be a small string array.
// - Honeypot field `website`: bots fill it, humans never see it — a
//   non-empty value is rejected without touching the DB.
// - CORS origins pinned in `_shared/http.ts` (no more `*`).
// NOTE (4.6 follow-up): the product/spec allow-lists still live in the
// Flutter builder; unifying them into ONE `packQuoteColumns`-style source
// shared by Dart + TS is tracked separately.

const ALLOW_HEADERS = "authorization, x-client-info, apikey, content-type";
const ALLOW_METHODS = "POST, OPTIONS";

const str = (v: unknown, max: number) =>
  typeof v === "string" ? v.trim().slice(0, max) : "";

const isValidEmail = (e: string) =>
  e.length >= 3 && e.length <= 254 && /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e);

Deno.serve(async (req: Request) => {
  const cors = corsHeaders(req, ALLOW_HEADERS, ALLOW_METHODS);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(cors, { error: "method_not_allowed" }, 405);

  const retryAfter = await rateLimit(req, "pack-quote", 5, 60 * 60_000);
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

  const raw = await req.text().catch(() => null);
  const parsed = raw === null ? { ok: false as const } : readJsonWithLimit(raw, 16 * 1024);
  if (!parsed.ok || parsed.value === null || typeof parsed.value !== "object") {
    return json(cors, { error: "invalid_json" }, 400);
  }
  const body = parsed.value as Record<string, unknown>;

  // Honeypot: the client never sends this field.
  if (typeof body.website === "string" && body.website.trim() !== "") {
    return json(cors, { error: "invalid_request" }, 422);
  }

  const firstName = str(body.first_name, 60);
  const lastName = str(body.last_name, 60);
  const email = str(body.email, 254);
  const phone = str(body.phone, 32);

  // Mirror the client-side BagBuilderState.canProceed rules.
  if (!firstName || !lastName) return json(cors, { error: "missing_name" }, 422);
  if (!isValidEmail(email)) return json(cors, { error: "invalid_email" }, 422);
  if (phone.replace(/\D/g, "").length < 6) {
    return json(cors, { error: "invalid_phone" }, 422);
  }

  const extrasRaw = Array.isArray(body.extras) ? body.extras : [];
  if (extrasRaw.length > 10 || !extrasRaw.every((e) => typeof e === "string")) {
    return json(cors, { error: "invalid_extras" }, 422);
  }
  const extras = (extrasRaw as string[]).map((e) => e.trim().slice(0, 40));

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data, error } = await supabase
    .from("pack_quotes")
    .insert({
      product: str(body.product, 80),
      layers: str(body.layers, 40),
      shape: str(body.shape, 40),
      size: str(body.size, 40),
      material: str(body.material, 40),
      finish: str(body.finish, 40),
      extras,
      quantity: str(body.quantity, 24),
      first_name: firstName,
      last_name: lastName,
      company: str(body.company, 80),
      country: str(body.country, 80),
      email,
      phone,
      notes: str(body.notes, 1000),
    })
    .select("reference")
    .single();

  if (error) {
    console.error("pack_quotes insert failed:", error.message);
    return json(cors, { error: "insert_failed" }, 500);
  }

  return json(cors, { reference: data.reference }, 201);
});
