import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { corsHeaders, json, rateLimit } from "../_shared/http.ts";

// pack-admin-quotes: reads pack_quotes for the pack_app admin screen.
// Auth = two factors: gateway verify_jwt (public anon key is a valid JWT)
// + X-Admin-Pin checked HERE (server-side; the client never stores it).
// Row access stays service_role-only (pack_quotes RLS has zero policies).
//
// STAGE A hardening (remediation 1.2, SEC-01/SEC-11):
// - FAILS CLOSED: no ADMIN_PIN secret -> 500 `misconfigured`, never a
//   fallback. (The demo-only `?? '1971'` fallback is DELETED — set the
//   secret before deploying: `supabase secrets set ADMIN_PIN=<random>`.)
// - Per-IP throttle on the 401 path: 20 attempts / 10 min -> 429.
//   (Full exponential backoff + lockout is Stage B with Supabase Auth,
//   remediation 5.7, which deletes the PIN entirely.)
// - The select lists ONLY the columns the admin UI renders.

const ALLOW_HEADERS =
  "authorization, x-client-info, apikey, content-type, x-admin-pin";
const ALLOW_METHODS = "GET, OPTIONS";

Deno.serve(async (req: Request) => {
  const cors = corsHeaders(req, ALLOW_HEADERS, ALLOW_METHODS);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "GET") return json(cors, { error: "method_not_allowed" }, 405);

  const expectedPin = Deno.env.get("ADMIN_PIN");
  if (!expectedPin) {
    console.error("pack-admin-quotes: ADMIN_PIN secret is not set — failing closed");
    return json(cors, { error: "misconfigured" }, 500);
  }

  const retryAfter = rateLimit(req, "pack-admin-pin", 20, 10 * 60_000);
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

  if ((req.headers.get("x-admin-pin") ?? "") !== expectedPin) {
    return json(cors, { error: "unauthorized" }, 401);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data, error } = await supabase
    .from("pack_quotes")
    .select(
      "reference,product,layers,shape,size,material,finish,extras,quantity,first_name,last_name,company,country,email,phone,notes,created_at",
    )
    .order("created_at", { ascending: false })
    .limit(100);

  if (error) {
    console.error("pack_quotes select failed:", error.message);
    return json(cors, { error: "query_failed" }, 500);
  }

  return json(cors, { quotes: data }, 200);
});
