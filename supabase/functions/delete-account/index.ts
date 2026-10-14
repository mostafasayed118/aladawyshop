import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS, corsHeaders, guardPost, json, readJsonObject, serviceRoleClient, verifyUserJwt } from "../_shared/http.ts";

// delete-account: user-initiated SELF-SERVICE account deletion
// (DELETE-ACCT-1, 2026-10-14).
//
// Why a function: auth.admin.deleteUser needs service_role, which must
// never reach a device. The user proves their identity with their own JWT
// (gateway verify_jwt=true + SEC-03 re-verification); the function swaps
// it for the service role to perform the deletion.
//
// Contract (POST):
//   headers: Authorization: Bearer <user JWT>
//   body:    {} (empty object on purpose  the JWT IS the authority, the
//            function sends no user data of its own).
//   200:     { deleted: true }
//
// Error shapes (all { error: string }):
//   400 invalid_json   -- oversized/unparseable/non-object body
//   401 unauthorized   -- missing/invalid user JWT (SEC-03, fail closed)
//   429 rate_limited   -- 3 attempts/hour/IP (destructive action: strict
//                         budget; the limiter is fail-closed in the shared
//                         prelude)
//   500 delete_failed  -- any storage/service failure (fail closed, logged)
//
// Scope: deletes the memberships (user_companies  the ONLY source of
// company access, multitenancy.md §4; stale rows would keep surviving RLS
// predicates after the user is gone) THEN the auth user itself. Business
// rows (quotes, messages, ...) are deliberately NOT touched here: their
// retention is an owner ruling tracked in the DELETE-ACCT-1 report, not a
// client-trigger side effect.

Deno.serve(async (req: Request) => {
  const guarded = await guardPost(req, {
    namespace: "delete-account", limit: 3, windowMs: 60 * 60_000,
    allowHeaders: BASE_ALLOW_HEADERS, allowMethods: BASE_ALLOW_METHODS,
  });
  if (guarded !== null) return guarded;
  const cors = corsHeaders(req, BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS);

  const auth = req.headers.get("authorization") ?? "";
  if (!auth.toLowerCase().startsWith("bearer ")) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const jwt = auth.slice(7).trim();
  if (!jwt) return json(cors, { error: "unauthorized" }, 401);

  // SEC-03: verify the JWT against the Auth server  the gateway check
  // alone would also accept the anon/publishable key, which is not a user.
  const uid = await verifyUserJwt(jwt, cors);
  if (uid instanceof Response) return uid;

  const parsed = await readJsonObject(req, 4 * 1024, cors);
  if (parsed instanceof Response) return parsed;

  const supabase = serviceRoleClient();

  // 1) Memberships first: this releases every per-company RLS predicate
  // before the auth row disappears (see the header scope note).
  const { error: ucErr } = await supabase
    .from("user_companies")
    .delete()
    .eq("user_id", uid);
  if (ucErr) {
    console.error("user_companies delete failed:", ucErr.message);
    return json(cors, { error: "delete_failed" }, 500);
  }

  // 2) The auth user itself (service role required; cascades the GoTrue
  // owned data).
  const { error: authErr } = await supabase.auth.admin.deleteUser(uid);
  if (authErr) {
    console.error("auth.admin.deleteUser failed:", authErr.message);
    return json(cors, { error: "delete_failed" }, 500);
  }

  return json(cors, { deleted: true }, 200);
});
