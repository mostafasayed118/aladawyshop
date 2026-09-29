import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// pack-quote: guest quote submissions from the Al Adawy Pack bag builder.
// Gateway (verify_jwt=true) requires a valid JWT — the app sends its
// publishable key as Bearer. Row writes go through the service role so the
// pack_quotes table stays locked (RLS on, zero anon policies).

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const str = (v: unknown) => (typeof v === "string" ? v.trim() : "");

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const body = await req.json().catch(() => null);
  if (body === null || typeof body !== "object") {
    return json({ error: "invalid_json" }, 400);
  }

  const firstName = str(body.first_name);
  const lastName = str(body.last_name);
  const email = str(body.email);
  const phone = str(body.phone);

  // Mirror the client-side BagBuilderState.canProceed rules.
  if (!firstName || !lastName) return json({ error: "missing_name" }, 422);
  if (!email.includes("@")) return json({ error: "invalid_email" }, 422);
  if (phone.length < 6) return json({ error: "invalid_phone" }, 422);

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data, error } = await supabase
    .from("pack_quotes")
    .insert({
      product: str(body.product),
      layers: str(body.layers),
      shape: str(body.shape),
      size: str(body.size),
      material: str(body.material),
      finish: str(body.finish),
      extras: Array.isArray(body.extras) ? body.extras : [],
      quantity: str(body.quantity),
      first_name: firstName,
      last_name: lastName,
      company: str(body.company),
      country: str(body.country),
      email,
      phone,
      notes: str(body.notes),
    })
    .select("reference")
    .single();

  if (error) {
    console.error("pack_quotes insert failed:", error.message);
    return json({ error: "insert_failed" }, 500);
  }

  return json({ reference: data.reference }, 201);
});
