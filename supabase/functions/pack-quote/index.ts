import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS, corsHeaders, guardPost, honeypotFilled, json, readJsonObject, serviceRoleClient, str } from "../_shared/http.ts";
import { isValidEmail, isValidPhone } from "../_shared/validate.ts";
import { isAllowedOrBlank, PACK_SPEC } from "../_shared/pack_spec.ts";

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
// - SPEC ALLOW-LISTS (2026-11-07): every builder field must be one of the
//   wizard's own option ids (`_shared/pack_spec.ts`), so the table can only
//   hold specs the product actually offers. `''` = not answered (nullable
//   columns), and the product slug may be blank (builder opened directly).

// shared strict validators live in ../_shared/validate.ts (W3a).

Deno.serve(async (req: Request) => {
  const guarded = await guardPost(req, {
    namespace: "pack-quote", limit: 5, windowMs: 60 * 60_000,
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

  // Mirror the client-side BagBuilderState.canProceed rules.
  // Server is the strict floor; clients catch up opportunistically.
  if (!firstName || !lastName) return json(cors, { error: "missing_name" }, 422);
  if (!isValidEmail(email)) return json(cors, { error: "invalid_email" }, 422);
  if (!isValidPhone(phone)) {
    return json(cors, { error: "invalid_phone" }, 422);
  }

  const extrasRaw = Array.isArray(body.extras) ? body.extras : [];
  if (extrasRaw.length > 10 || !extrasRaw.every((e) => typeof e === "string")) {
    return json(cors, { error: "invalid_extras" }, 422);
  }
  const extras = (extrasRaw as string[]).map((e) => e.trim().slice(0, 40));

  // SPEC ALLOW-LISTS (2026-11-07): the closed vocabulary of the wizard.
  // Distinct error per family so the client's diagnostic (and the Deno tests)
  // can tell WHICH field was refused, without echoing the value.
  const product = str(body.product, 80);
  const layers = str(body.layers, 40);
  const shape = str(body.shape, 40);
  const size = str(body.size, 40);
  const material = str(body.material, 40);
  const finish = str(body.finish, 40);
  const quantity = str(body.quantity, 24);

  if (!isAllowedOrBlank(product, PACK_SPEC.products)) {
    return json(cors, { error: "invalid_product" }, 422);
  }
  if (!isAllowedOrBlank(layers, PACK_SPEC.layers)) {
    return json(cors, { error: "invalid_layers" }, 422);
  }
  if (!isAllowedOrBlank(shape, PACK_SPEC.shapes)) {
    return json(cors, { error: "invalid_shape" }, 422);
  }
  if (!isAllowedOrBlank(size, PACK_SPEC.sizes)) {
    return json(cors, { error: "invalid_size" }, 422);
  }
  if (!isAllowedOrBlank(material, PACK_SPEC.materials)) {
    return json(cors, { error: "invalid_material" }, 422);
  }
  if (!isAllowedOrBlank(finish, PACK_SPEC.finishes)) {
    return json(cors, { error: "invalid_finish" }, 422);
  }
  if (!isAllowedOrBlank(quantity, PACK_SPEC.quantities)) {
    return json(cors, { error: "invalid_quantity" }, 422);
  }
  if (!extras.every((e) => e === "" || PACK_SPEC.extras.includes(e))) {
    return json(cors, { error: "invalid_extras" }, 422);
  }

  const supabase = serviceRoleClient();

  const { data, error } = await supabase
    .from("pack_quotes")
    .insert({
      product,
      layers,
      shape,
      size,
      material,
      finish,
      extras,
      quantity,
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
