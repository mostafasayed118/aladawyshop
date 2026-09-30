/// Shared HTTP helpers for all Adawy Edge Functions (remediation 1.1).
///
/// Every function imports this module — CORS, JSON envelope and the
/// Postgres-backed rate limiter live HERE, not copy-pasted 3×.
///
/// Security notes:
/// - Origins are pinned (remediation SEC-10): `*` is NEVER echoed. Requests
///   without an `Origin` header (Flutter/Dio, curl, server-to-server) skip
///   the ACAO header entirely — they don't need it.
/// - `ALLOWED_ORIGINS` (comma-separated) overrides the built-in list via
///   `supabase secrets set ALLOWED_ORIGINS="https://a.com,https://b.com"`.
/// - The rate limiter counts in Postgres via the `rl_hit` SECURITY DEFINER
///   RPC (TASK 17): the in-memory Map was per-isolate (62-request burst →
///   zero 429) and Deno.openKv does not exist in the Edge Runtime (TASK 16
///   incident). Postgres is the shared truth both functions already need —
///   limiter failure is fail-closed (500), no new failure mode.

import { createClient } from "jsr:@supabase/supabase-js@2";

const DEFAULT_ORIGINS = [
  "http://localhost:3000",
  "http://localhost:8080",
  "http://localhost:5000",
];

function allowedOrigins(): string[] {
  const raw = Deno.env.get("ALLOWED_ORIGINS") ?? "";
  const extra = raw.split(",").map((s) => s.trim()).filter(Boolean);
  return [...DEFAULT_ORIGINS, ...extra];
}

/// CORS headers for this request. Allowed origins are echoed (with `Vary:
/// Origin`); anything else gets no `Access-Control-Allow-Origin`, so a
/// hostile browser page can neither read responses nor send the privileged
/// headers (`x-admin-pin`, `x-company-id`, `idempotency-key`).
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

function rlSupabase() {
  // Created per call (cheap object; the RPC itself is one HTTP hop) —
  // mirroring the functions' own createClient usage keeps the rpc() typing
  // resolved the same way.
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
  const { data, error } = await rlSupabase().rpc("rl_hit", {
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
