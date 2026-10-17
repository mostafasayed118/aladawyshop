/// Shared HTTP helpers for all Adawy Edge Functions (remediation 1.1).
///
/// Every function imports this module — CORS, JSON envelope and the
/// Postgres-backed rate limiter live HERE, not copy-pasted 3×.
///
/// Security notes:
/// - Origins are pinned (remediation SEC-10): `*` is NEVER echoed. Requests
///   without an `Origin` header (Flutter/Dio, curl, server-to-server) skip
///   the ACAO header entirely — they don't need it.
/// - `ALLOWED_ORIGINS` (comma-separated) adds to the built-in list via
///   `supabase secrets set ALLOWED_ORIGINS="https://a.com,https://b.com"`.
/// - AUD7-1: the localhost dev origins are NOT built in anymore — a page
///   served from the user's own machine must not call these functions
///   cross-origin in production. Dev setups opt in per project via
///   `supabase secrets set ALLOW_LOCALHOST_ORIGINS=true` (never in prod).
/// - The rate limiter counts in Postgres via the `rl_hit` SECURITY DEFINER
///   RPC (TASK 17): the in-memory Map was per-isolate (62-request burst →
///   zero 429) and Deno.openKv does not exist in the Edge Runtime (TASK 16
///   incident). Postgres is the shared truth both functions already need —
///   limiter failure is fail-closed (500), no new failure mode.

import { createClient } from "jsr:@supabase/supabase-js@2";

// AUD7-1: opt-in only (see the module note above) — empty by default in
// production; the ALLOWED_ORIGINS secret still extends whatever this list
// holds.
const DEFAULT_ORIGINS = Deno.env.get("ALLOW_LOCALHOST_ORIGINS") === "true"
  ? [
    "http://localhost:3000",
    "http://localhost:8080",
    "http://localhost:5000",
  ]
  : [];

function allowedOrigins(): string[] {
  const raw = Deno.env.get("ALLOWED_ORIGINS") ?? "";
  const extra = raw.split(",").map((s) => s.trim()).filter(Boolean);
  return [...DEFAULT_ORIGINS, ...extra];
}

/// Base CORS allow-list consts (C1): the scaffold every POST-only function
/// starts from. The strings are BYTE-SENSITIVE CORS contract — compose
/// supersets FROM these (e.g. push_outbox_batch appends its two extra
/// headers); never retype them locally.
export const BASE_ALLOW_HEADERS =
  "authorization, x-client-info, apikey, content-type";
export const BASE_ALLOW_METHODS = "POST, OPTIONS";

/// CORS headers for this request. Allowed origins are echoed (with `Vary:
/// Origin`); anything else gets no `Access-Control-Allow-Origin`, so a
/// hostile browser page can neither read responses nor send the privileged
/// headers (`authorization`, `x-company-id`, `idempotency-key`).
export function corsHeaders(
  req: Request,
  allowHeaders: string,
  allowMethods: string,
): Record<string, string> {
  const origin = req.headers.get("origin") ?? "";
  const base: Record<string, string> = {
    "Access-Control-Allow-Headers": allowHeaders,
    "Access-Control-Allow-Methods": allowMethods,
    "Vary": "Origin",
  };
  if (origin !== "" && allowedOrigins().includes(origin)) {
    base["Access-Control-Allow-Origin"] = origin;
  }
  return base;
}

export function json(
  headers: Record<string, string>,
  body: unknown,
  status: number,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, "Content-Type": "application/json" },
  });
}

// ── Rate limiting (remediation SEC-11; TASK 17: shared Postgres) ──────

/// Service-role client for trusted server-side writes/reads. Created per
/// call (cheap object) — mirroring the functions' own createClient usage
/// keeps the rpc()/from() typing resolved the same way.
export function serviceRoleClient() {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
}

export function clientIp(req: Request): string {
  // TASK 20 live-probe evidence (2026-09-30): the platform REPLACES client
  // X-Forwarded-For (spoofed entries never reached a bucket) and REJECTS a
  // spoofed CF-Connecting-IP at the edge with 403 — so cf-connecting-ip is
  // the platform-authoritative source; rightmost XFF is the fallback for a
  // single trusted proxy hop.
  const xff = req.headers.get("x-forwarded-for");
  const xffLast = xff !== null ? xff.split(",").pop()!.trim() : "";
  return req.headers.get("cf-connecting-ip") ??
    req.headers.get("x-real-ip") ??
    (xffLast !== "" ? xffLast : "unknown");
}

/// Fixed-window counter in Postgres via `rl_hit` (SECURITY DEFINER,
/// service_role-only): one bucket per (namespace, client IP, window),
/// shared across every isolate of the function. `windowId = epoch /
/// windowMs` rolls the window; `rl_hit` deletes closed windows itself.
/// Throws on RPC failure → caller answers 500 (FAIL-CLOSED: the operation
/// needs the DB anyway, so a limiter outage means the request cannot be
/// served safely — the client already retries with backoff).
export async function rateLimit(
  req: Request,
  namespace: string,
  limit: number,
  windowMs: number,
): Promise<number | null> {
  const now = Date.now();
  const windowId = Math.floor(now / windowMs);
  const windowLeft = Math.ceil(((windowId + 1) * windowMs - now) / 1000);
  const { data, error } = await serviceRoleClient().rpc("rl_hit", {
    p_namespace: namespace,
    p_bucket: clientIp(req),
    p_window_id: windowId,
    p_increment: 1,
  });
  if (error !== null) {
    console.error("rateLimit unavailable, failing closed:", error.message);
    throw new Error("rate_limiter_unavailable");
  }
  const hits = typeof data === "number" ? data : Number(data ?? 1);
  if (hits > limit) return windowLeft;
  return null;
}

/// Reads the request body with a byte cap (remediation SEC-08/SEC-11; TASK
/// 20: byte-accurate). Rejects BEFORE reading when a declared content-length
/// exceeds the cap, streams the rest counting BYTES and aborts mid-stream
/// past the cap (a lying small content-length cannot make us buffer the
/// whole body), and parses from UTF-8 bytes — never from UTF-16 `.length`.
/// Returns `{ ok: false }` when the body is missing, oversized, or not
/// JSON — callers answer 400/413 without touching the DB.
export async function readJsonWithLimit(
  req: Request,
  maxBytes: number,
): Promise<{ ok: true; value: unknown } | { ok: false }> {
  const declaredLen = req.headers.get("content-length");
  if (declaredLen !== null) {
    const declared = Number(declaredLen);
    if (Number.isFinite(declared) && declared > maxBytes) return { ok: false };
  }
  const reader = req.body?.getReader();
  if (!reader) return { ok: false };
  const chunks: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel();
      return { ok: false };
    }
    chunks.push(value);
  }
  const body = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    body.set(chunk, offset);
    offset += chunk.byteLength;
  }
  try {
    return { ok: true, value: JSON.parse(new TextDecoder().decode(body)) };
  } catch {
    return { ok: false };
  }
}

// ── Common request prelude (W6 hoist) ─────────────────────────────────────

/// Trim + cap a client-supplied string; non-strings collapse to "".
export const str = (v: unknown, max: number) =>
  typeof v === "string" ? v.trim().slice(0, max) : "";

/// Canonical UUID shape for client-supplied identifiers (pack/quote/chat).
export const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/// The shared prelude of every POST-only function, verbatim:
/// OPTIONS preflight → 405 method guard → per-IP rate limit (429 +
/// Retry-After, fail-closed: an rpc() throw propagates to the caller's
/// 500 path unchanged). Returns `null` when the request may proceed.
export async function guardPost(
  req: Request,
  opts: {
    namespace: string;
    limit: number;
    windowMs: number;
    allowHeaders: string;
    allowMethods: string;
  },
): Promise<Response | null> {
  const cors = corsHeaders(req, opts.allowHeaders, opts.allowMethods);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json(cors, { error: "method_not_allowed" }, 405);
  const retryAfter = await rateLimit(req, opts.namespace, opts.limit, opts.windowMs);
  if (retryAfter !== null) {
    const res = json(cors, { error: "rate_limited" }, 429);
    res.headers.set("Retry-After", String(retryAfter));
    return res;
  }
  return null;
}

/// Reads the body through readJsonWithLimit and OWNS the shared 400 branch:
/// missing/oversized/unparseable/null/non-object → 400 `invalid_json`.
/// The object test is deliberately the SAME predicate as before the hoist —
/// a JSON array passes it (push_outbox_batch's batch shape relies on that),
/// so the caller re-narrows with Array.isArray as needed.
export async function readJsonObject(
  req: Request,
  maxBytes: number,
  cors: Record<string, string>,
): Promise<Record<string, unknown> | Response> {
  const parsed = await readJsonWithLimit(req, maxBytes);
  if (!parsed.ok || parsed.value === null || typeof parsed.value !== "object") {
    return json(cors, { error: "invalid_json" }, 400);
  }
  return parsed.value as Record<string, unknown>;
}

/// Honeypot predicate (C2): the invisible `website` field — bots fill it,
/// our clients never send it. Pure boolean; the caller owns the
/// `invalid_request` 422 response (the cors/json objects are function-local
/// at every call site).
export function honeypotFilled(v: unknown): boolean {
  return typeof v === "string" && v.trim() !== "";
}

/// SEC-03: verifies a request's user JWT against the Auth server via the
/// anon client — the gateway check alone would also accept the anon/
/// publishable key, which is not a user. Returns the verified user id, or
/// the 401 Response the caller returns as-is (the exact pre-hoist shape:
/// `json(cors, { error: "unauthorized" }, 401)`).
export async function verifyUserJwt(
  jwt: string,
  cors: Record<string, string>,
): Promise<string | Response> {
  const anon = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );
  const { data: userData, error: userErr } = await anon.auth.getUser(jwt);
  if (userErr || !userData.user) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  return userData.user.id;
}
