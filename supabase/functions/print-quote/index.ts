import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS, corsHeaders, guardPost, honeypotFilled, json, readJsonObject, serviceRoleClient, str } from "../_shared/http.ts";
import { isValidEmail, isValidPhone } from "../_shared/validate.ts";

// print-quote: guest quote submissions from the Al Adawy Print wizard
// (PRINT-BACKEND wave C). Structural mirror of pack-quote with print's
// PAYLOAD CONTRACT v1 (apps/print_app/lib/shared/domain/print_quote_payload.dart
// — three-places rule: change this file's insert fields + that builder +
// print_api_client_test.dart's key-set test TOGETHER, never one).
//
// Gateway (verify_jwt=true) requires a valid JWT — the app sends its
// publishable key as Bearer. Row writes go through the service role so the
// print_quotes table stays locked (RLS on, zero write policies, revoke on
// anon/public — the print_quotes_capture migration).
//
// Hardening mirrors pack-quote verbatim:
// - Per-IP rate limit: 5 submissions / hour -> 429 (guest PII sink).
// - Body capped at 16 KB before parsing.
// - Every string capped.
// - Honeypot field `website`: bots fill it, humans never see it — a
//   non-empty value is rejected without touching the DB.
// - CORS origins pinned in `_shared/http.ts` (no more `*`).
//
// DELIBERATE DEVIATION from pack-quote validation: the contact gates mirror
// the print client EXACTLY (PrintQuoteState.canProceed: email contains '@',
// phone trims to >= 6 chars) — pack's stricter email regex / digit-count
// would 422 client-valid submissions (stale contract). The 422 path exists
// for the honeypot and stale builds, not for stricter-than-client rules.

Deno.serve(async (req: Request) => {
  const guarded = await guardPost(req, {
    namespace: "print-quote", limit: 5, windowMs: 60 * 60_000,
    allowHeaders: BASE_ALLOW_HEADERS, allowMethods: BASE_ALLOW_METHODS,
  });
  if (guarded !== null) return guarded;
  const cors = corsHeaders(req, BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS);

  const parsed = await readJsonObject(req, 16 * 1024, cors);
  if (parsed instanceof Response) return parsed;
  const body = parsed;

  // Honeypot: the client never sends this field.
  if (honeypotFilled(body.website)) {
    return json(cors, { error: "invalid_request" }, 422);
  }

  const firstName = str(body.first_name, 60);
  const lastName = str(body.last_name, 60);
  const email = str(body.email, 254);
  const phone = str(body.phone, 32);

  // Mirror the client-side PrintQuoteState.canProceed contact rules exactly.
  // Server is the strict floor; clients catch up opportunistically.
  if (!firstName || !lastName) return json(cors, { error: "missing_name" }, 422);
  if (!isValidEmail(email)) return json(cors, { error: "invalid_email" }, 422);
  if (!isValidPhone(phone)) {
    return json(cors, { error: "invalid_phone" }, 422);
  }

  const supabase = serviceRoleClient();

  const { data, error } = await supabase
    .from("print_quotes")
    .insert({
      from_product: str(body.from_product, 80),
      paper: str(body.paper, 40),
      size: str(body.size, 40),
      custom_size: str(body.custom_size, 200),
      finish: str(body.finish, 40),
      quantity: str(body.quantity, 24),
      first_name: firstName,
      last_name: lastName,
      company: str(body.company, 80),
      email,
      phone,
      notes: str(body.notes, 1000),
    })
    .select("reference")
    .single();

  if (error) {
    console.error("print_quotes insert failed:", error.message);
    return json(cors, { error: "insert_failed" }, 500);
  }

  return json(cors, { reference: data.reference }, 201);
});
