import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// pack-admin-quotes: reads pack_quotes for the pack_app admin screen.
// Auth = two factors: gateway verify_jwt (public anon key is a valid JWT)
// + X-Admin-Pin checked HERE (server-side; the client never stores it).
// Row access stays service_role-only (pack_quotes RLS has zero policies).

// TODO(prod): remove fallback, set via supabase secrets
// (`supabase secrets set ADMIN_PIN=<random>` then delete the ?? fallback).
// DEMO FALLBACK exists because the deploy token lacks
// edge_functions_secrets_write — approved as demo-only 2026-09-29.
const expectedPin = Deno.env.get("ADMIN_PIN") ?? "1971";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-admin-pin",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "GET") return json({ error: "method_not_allowed" }, 405);

  if ((req.headers.get("x-admin-pin") ?? "") !== expectedPin) {
    return json({ error: "unauthorized" }, 401);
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
    return json({ error: "query_failed" }, 500);
  }

  return json({ quotes: data }, 200);
});
