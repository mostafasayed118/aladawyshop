/// Shared HTTP helpers for all Adawy Edge Functions (remediation 1.1).
///
/// Every function imports this module — CORS, JSON envelope and the
/// best-effort in-memory rate limiter live HERE, not copy-pasted 3×.
///
/// Security notes:
/// - Origins are pinned (remediation SEC-10): `*` is NEVER echoed. Requests
///   without an `Origin` header (Flutter/Dio, curl, server-to-server) skip
///   the ACAO header entirely — they don't need it.
/// - `ALLOWED_ORIGINS` (comma-separated) overrides the built-in list via
///   `supabase secrets set ALLOWED_ORIGINS="https://a.com,https://b.com"`.
/// - The rate limiter is best-effort per isolate (Edge Runtime may run many
///   isolates; a Redis/Deno KV counter is the follow-up if abuse appears).
///   It still stops single-source floods, which is the threat at hand.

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

// ── Rate limiting (remediation SEC-11) ────────────────────────────────

interface Bucket {
  count: number;
  resetAt: number;
}

const buckets = new Map<string, Bucket>();

function clientIp(req: Request): string {
  const fwd = req.headers.get("x-forwarded-for");
  if (fwd) return fwd.split(",")[0].trim();
  return req.headers.get("cf-connecting-ip") ??
    req.headers.get("x-real-ip") ??
    "unknown";
}

setInterval(() => {
  const now = Date.now();
  for (const [k, b] of buckets) {
    if (b.resetAt <= now) buckets.delete(k);
  }
}, 60_000).unref?.();

/// Fixed-window check. Returns `null` when allowed, or the seconds until
/// reset when the caller must answer 429 (with `Retry-After`).
export function rateLimit(
  req: Request,
  namespace: string,
  limit: number,
  windowMs: number,
): number | null {
  const key = `${namespace}:${clientIp(req)}`;
  const now = Date.now();
  const cur = buckets.get(key);
  if (cur === undefined || cur.resetAt <= now) {
    buckets.set(key, { count: 1, resetAt: now + windowMs });
    return null;
  }
  cur.count += 1;
  if (cur.count > limit) {
    return Math.ceil((cur.resetAt - now) / 1000);
  }
  return null;
}

/// Reads the body with a byte cap (remediation SEC-08/SEC-11). Returns
/// `{ ok: false }` when the body is missing, oversized, or not JSON —
/// callers answer 400/413 without touching the DB.
export function readJsonWithLimit(
  text: string | null,
  maxBytes: number,
): { ok: true; value: unknown } | { ok: false } {
  if (text === null || text.length > maxBytes) return { ok: false };
  try {
    return { ok: true, value: JSON.parse(text) };
  } catch {
    return { ok: false };
  }
}
