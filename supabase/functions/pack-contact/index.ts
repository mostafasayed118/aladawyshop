import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS, corsHeaders, guardPost, honeypotFilled, json, readJsonObject, serviceRoleClient, str } from "../_shared/http.ts";
import { isValidEmail, isValidPhone } from "../_shared/validate.ts";

// pack-contact: guest contact-form submissions from the pack_app contact
// screen (TASK PACK-BACKEND-2). Repeats the pack-quote pattern: the gateway
// (verify_jwt=true) requires a valid JWT — the app sends its publishable
// key as Bearer. The row write goes through the service_role client so
// pack_contact_messages stays locked (RLS on, ZERO policies — the
// `ref` column default composes CT-<year>-<seq> via pack_contact_ref_seq,
// mirroring pack_quotes.reference).
//
// Validation runs the strict `_shared/validate.ts` rule
// (`isValidEmail` / `isValidPhone`), which is the single source of
// truth. The `@`-contains / 6-char wording is the OLD client
// (`contact_cubit.dart`) rule, kept only as history — never
// re-introduce a stricter-than-server client gate. Length caps
// below only truncate oversized input (pack-quote str() style).
//
// Fails closed: no ADMIN_PIN-style fallback anywhere. The service_role env
// is platform-injected; if anything is missing the insert fails -> 500,
// never a degraded or unauthenticated write path.

Deno.serve(async (req: Request) => {
  // Guest PII sink — same 5/hour per-IP budget as pack-quote (fail-closed).
  const guarded = await guardPost(req, {
    namespace: "pack-contact", limit: 5, windowMs: 60 * 60_000,
    allowHeaders: BASE_ALLOW_HEADERS, allowMethods: BASE_ALLOW_METHODS,
  });
  if (guarded !== null) return guarded;
  const cors = corsHeaders(req, BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS);

  const parsed = await readJsonObject(req, 16 * 1024, cors);
  if (parsed instanceof Response) return parsed;
  const body = parsed;

  // Honeypot: the app never sends this field.
  if (honeypotFilled(body.website)) {
    return json(cors, { error: "invalid_request" }, 422);
  }

  const name = str(body.name, 120);
  const email = str(body.email, 254);
  const phone = str(body.phone, 32);
  const message = str(body.message, 2000);

  // Mirror ContactState.canSubmit (contact_cubit.dart) — mock parity.
  // Server is the strict floor; clients catch up opportunistically.
  if (!name) return json(cors, { error: "missing_name" }, 422);
  if (!isValidEmail(email)) return json(cors, { error: "invalid_email" }, 422);
  if (!isValidPhone(phone)) return json(cors, { error: "invalid_phone" }, 422);

  const supabase = serviceRoleClient();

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
