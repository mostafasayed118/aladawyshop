import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { create } from "https://deno.land/x/djwt@v3.0.2/mod.ts";
import { BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS, corsHeaders, guardPost, json, serviceRoleClient } from "../_shared/http.ts";

// send-push (2C-3, 2026-10-07): the push SEND path for the notification
// campaign. Producers (2A1/2A2 + the 2C-3 outbox extension) fill
// public.push_outbox; THIS function claims pending rows and delivers them
// via FCM HTTP v1.
//
// Auth posture — mirrors push_outbox_batch exactly (guardPost prelude:
// 405/429 + bearer check 401), then service_role-ONLY authorization: the
// gateway (config.toml verify_jwt=true) has already verified the JWT
// signature, so decoding the payload's role claim is signature-trusted;
// anything but role === 'service_role' → 403.
//
// Invocation (PM ruling, 2C-3): the fn claims+sends WHEN INVOKED — no
// cron/pg_net in this task. Invocation sources: client apps on their
// existing app-start/refresh paths (the 1-line client call rides the
// NEXT task, including its credential bridge) plus manual probes. Until
// that bridge lands, user JWTs answer 403 by design and manual
// service_role invocations drive delivery.
//
// LATENCY TRADEOFF (PM-ratified, disclosed): invocation-driven sends only
// — a pg_cron/pg_net per-minute invoker is OUT OF SCOPE for 2C-3 (network
// surface) and lands as a follow-up task if the owner wants tight latency.
// Push latency is therefore bounded by whenever the next invocation
// happens, not by the producer event.
//
// Claim → send → mark flow:
//   1. claim_push_outbox(100) (SECURITY DEFINER RPC): FOR UPDATE SKIP
//      LOCKED, oldest-first; bumps attempts AT CLAIM (the claim IS the
//      send attempt starting); rows pushed past attempts > 5 are parked
//      dead-letter (sent_at = now) inside the RPC and NOT returned.
//   2. notifications for the claimed ids are fetched (service client —
//      RLS-free), recipients resolved from fcm_tokens by
//      (user_id, company_id) — one FCM send per token, no platform/app
//      filter (Android-only today is a fact of the registry, not a rule).
//   3. FCM HTTP v1: POST /v1/projects/<FIREBASE_PROJECT_ID>/messages:send
//      with an OAuth2 access token minted in-function from the
//      FIREBASE_* edge secrets (RS256 JWT assertion → token exchange,
//      cached per isolate until 60s before expiry). Values are NEVER
//      logged — fn logs carry recipient-counts/status codes only.
//   4. Marking: an outbox row is marked sent_at = now when at least one
//      of its token sends succeeded — or when it has NO tokens at all
//      (nothing deliverable; retry churn would burn its 5 attempts for
//      nothing). Rows whose sends ALL failed non-404 stay pending (the
//      claim already bumped attempts) — retried on the next invocation.
//   5. Self-healing registry: token responses of 404 / 410 / error.status
//      UNREGISTERED|NOT_FOUND → the fcm_tokens row is DELETED.
//
// Copy: push titles are a PER-LOCALE static map (device-tray system
// surface, not in-app copy — server-side TS hardcoding the AR/EN map is
// the ratified 2C-4 design, not a l10n violation). The locale comes from
// fcm_tokens.locale (registry column, 20261007000008) and is selected
// PER TOKEN — an ar-locale device gets the ar title, en/null/unknown
// gets en. Body is deliberately omitted (title-only tray entry — avoids
// leaking payload PII, e.g. contact emails, onto lock screens).
// Unmapped types fall back to the app name.
//
// Config guard: the FIREBASE_* secrets are checked BEFORE claiming — a
// misconfigured project answers 500 fcm_not_configured WITHOUT burning
// claim attempts on pending rows.
//
// Residual concurrency note (mirrors the claim RPC's header): the claim
// lock lives for the RPC call only — two near-simultaneous invocations
// can both claim the same still-pending rows (worst case: duplicate FCM
// send of one notification). Accepted under the ratified design (no
// claimed_at column).

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const TOKEN_ENDPOINT = "https://oauth2.googleapis.com/token";
const CLAIM_LIMIT = 100;
const MAX_ATTEMPTS = 5;

// Per-locale static titles per notification type (device-tray system
// surface; AR/EN map hardcodes server-side — ratified 2C-4 design).
// en keeps the 2C-3 strings verbatim; ar is the mirrored tray copy.
const TITLES: Record<string, Record<string, string>> = {
  en: {
    quote_submitted: "New quote",
    pack_quote_submitted: "New quote",
    print_quote_submitted: "New quote",
    quote_status: "Quote update",
    chat_message: "New reply",
  },
  ar: {
    quote_submitted: "عرض سعر جديد",
    pack_quote_submitted: "عرض سعر جديد",
    print_quote_submitted: "عرض سعر جديد",
    quote_status: "تحديث عرض السعر",
    chat_message: "رد جديد",
  },
};
const FALLBACK_TITLE = "Adawy";

interface ClaimedRow {
  outbox_id: number;
  notification_id: string;
  attempts: number;
}

interface NotifRow {
  id: string;
  company_id: string;
  user_id: string;
  type: string;
  payload: Record<string, unknown> | null;
}

interface TokenRow {
  token: string;
  user_id: string;
  company_id: string;
  locale: string | null;
}

// The gateway (verify_jwt=true) verified the signature — decode the
// payload's role claim without re-verifying (no JWKS fetch needed here;
// this mirrors the platform contract, not a bypass).
function decodeJwtPayload(jwt: string): Record<string, unknown> | null {
  const parts = jwt.split(".");
  if (parts.length !== 3) return null;
  try {
    const b64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = b64 + "=".repeat((4 - (b64.length % 4)) % 4);
    const json = atob(padded);
    return JSON.parse(new TextDecoder().decode(
      Uint8Array.from(json, (c) => c.charCodeAt(0)),
    ));
  } catch {
    return null;
  }
}

async function importPkcs8Key(pem: string): Promise<CryptoKey> {
  const body = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s+/g, "");
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
  return crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
}

// OAuth2 access token for FCM HTTP v1 — minted from the service account
// (JWT bearer assertion), cached per isolate until 60s before expiry.
let fcmTokenCache: { value: string; exp: number } | null = null;

async function getFcmAccessToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (fcmTokenCache !== null && fcmTokenCache.exp - 60 > now) {
    return fcmTokenCache.value;
  }
  const clientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL")!;
  const pem = (Deno.env.get("FIREBASE_PRIVATE_KEY") ?? "")
    .replace(/\\n/g, "\n");
  const key = await importPkcs8Key(pem);
  const assertion = await create(
    { alg: "RS256", typ: "JWT" },
    {
      iss: clientEmail,
      scope: FCM_SCOPE,
      aud: TOKEN_ENDPOINT,
      iat: now,
      exp: now + 3600,
    },
    key,
  );
  const res = await fetch(TOKEN_ENDPOINT, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) {
    console.error("fcm token exchange failed, status:", res.status);
    throw new Error("fcm_token_exchange_failed");
  }
  const body = await res.json();
  const expiresIn = typeof body.expires_in === "number"
    ? body.expires_in
    : 3600;
  fcmTokenCache = { value: String(body.access_token), exp: now + expiresIn };
  return fcmTokenCache.value;
}

// One FCM HTTP v1 send. dead=true ⇔ the token is gone from Firebase's
// registry (404/410, or an UNREGISTERED/NOT_FOUND error status) and the
// fcm_tokens row must self-heal away. Never logs the token or the body.
async function sendToFcm(
  accessToken: string,
  projectId: string,
  message: Record<string, unknown>,
): Promise<{ ok: boolean; dead: boolean; status: number }> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ message }),
    },
  );
  if (res.ok) return { ok: true, dead: false, status: res.status };
  let dead = res.status === 404 || res.status === 410;
  if (!dead) {
    try {
      const errBody = await res.json();
      const st = errBody?.error?.status;
      if (st === "UNREGISTERED" || st === "NOT_FOUND") dead = true;
    } catch {
      // status-code classification only
    }
  }
  return { ok: false, dead, status: res.status };
}

// AUD7-2 (audit #7 security fix): constant-time equality for the canary
// gate below — a plain `!==` on a secret is a timing oracle (impractical
// over network jitter; free to close). No early exit; a length mismatch is
// folded into the accumulator.
function constantTimeEquals(a: string, b: string): boolean {
  const ea = new TextEncoder().encode(a);
  const eb = new TextEncoder().encode(b);
  let diff = ea.length ^ eb.length;
  const len = Math.max(ea.length, eb.length);
  for (let i = 0; i < len; i++) diff |= (ea[i] ?? 0) ^ (eb[i] ?? 0);
  return diff === 0;
}

Deno.serve(async (req: Request) => {
  const guarded = await guardPost(req, {
    // 120/hour (2C-4 live-window fix): the per-minute cron invoker burns
    // 60/hour from ONE stable egress IP — the old 30/hour cap 429'd every
    // invocation after the first ~30 minutes of each hour, silently
    // breaking the <=60s push-latency guarantee. 120 = cron 60 + probes +
    // the future client bridge, with headroom; junk IPs still capped (the
    // fn answers 401/403 to anything without a service_role JWT anyway).
    namespace: "send-push", limit: 120, windowMs: 60 * 60_000,
    allowHeaders: BASE_ALLOW_HEADERS, allowMethods: BASE_ALLOW_METHODS,
  });
  if (guarded !== null) return guarded;
  const cors = corsHeaders(req, BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS);
  // CANARY 2026-10-12: exact-match gate on SERVICE_ROLE_KEY user secret (mismatch → 403).
  // AUD7-2: compare via constantTimeEquals (never `!==` on the secret).
  const canaryExpected = Deno.env.get("SERVICE_ROLE_KEY") ?? "";
  const canaryAuth = req.headers.get("authorization") ?? "";
  const canaryJwt = canaryAuth.toLowerCase().startsWith("bearer ")
    ? canaryAuth.slice(7).trim()
    : "";
  if (
    !canaryExpected || !canaryJwt ||
    !constantTimeEquals(canaryJwt, canaryExpected)
  ) {
    return json(cors, { error: "forbidden" }, 403);
  }

  const auth = req.headers.get("authorization") ?? "";
  if (!auth.toLowerCase().startsWith("bearer ")) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const jwt = auth.slice(7).trim();
  if (!jwt) return json(cors, { error: "unauthorized" }, 401);

  const payload = decodeJwtPayload(jwt);
  if (payload?.role !== "service_role") {
    return json(cors, { error: "forbidden" }, 403);
  }

  // Config guard BEFORE claiming: never burn attempts on a misconfigured
  // project (values are never logged).
  const projectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "";
  const clientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL") ?? "";
  const pemRaw = Deno.env.get("FIREBASE_PRIVATE_KEY") ?? "";
  if (!projectId || !clientEmail || !pemRaw) {
    console.error("fcm secrets missing");
    return json(cors, { error: "fcm_not_configured" }, 500);
  }

  const supabase = serviceRoleClient();

  // 1. Claim pending rows (FOR UPDATE SKIP LOCKED inside the RPC).
  const { data: claimed, error: claimErr } = await supabase
    .rpc("claim_push_outbox", { p_limit: CLAIM_LIMIT });
  if (claimErr) {
    console.error("claim failed:", claimErr.message);
    return json(cors, { error: "claim_failed" }, 500);
  }
  const rows = (claimed ?? []) as ClaimedRow[];
  if (rows.length === 0) return json(cors, { sent: 0, failed: 0 }, 200);

  // 2. The claimed notifications (service client — RLS-free).
  const notifIds = [...new Set(rows.map((r) => r.notification_id))];
  const { data: notifData, error: notifErr } = await supabase
    .from("notifications")
    .select("id, company_id, user_id, type, payload")
    .in("id", notifIds);
  if (notifErr) {
    console.error("notification lookup failed:", notifErr.message);
    return json(cors, { error: "notification_lookup_failed" }, 500);
  }
  const notifs = (notifData ?? []) as NotifRow[];
  const byId = new Map<string, NotifRow>(notifs.map((n) => [n.id, n]));

  // 3. Recipient tokens: (user_id, company_id) match per notification.
  const userIds = [...new Set(notifs.map((n) => n.user_id))];
  let tokens: TokenRow[] = [];
  if (userIds.length > 0) {
    const { data: tokenData, error: tokenErr } = await supabase
      .from("fcm_tokens")
      .select("token, user_id, company_id, locale")
      .in("user_id", userIds);
    if (tokenErr) {
      console.error("token lookup failed:", tokenErr.message);
      return json(cors, { error: "token_lookup_failed" }, 500);
    }
    tokens = (tokenData ?? []) as TokenRow[];
  }
  const tokensFor = (n: NotifRow): TokenRow[] =>
    tokens.filter(
      (t) => t.user_id === n.user_id && t.company_id === n.company_id,
    );

  // 4. Send — one FCM call per (notification × token).
  const accessToken = await getFcmAccessToken();
  const now = Date.now();
  const sentOutboxIds: number[] = [];
  const deadTokens = new Set<string>();
  let failedRows = 0;
  const tallies: { row: ClaimedRow; ok: number; fail: number }[] = [];
  const sendTasks: (() => Promise<void>)[] = [];

  for (const row of rows) {
    const n = byId.get(row.notification_id);
    if (!n) continue; // notification vanished (cascade) — nothing to send
    const recipients = tokensFor(n);
    if (recipients.length === 0) {
      // Nothing deliverable: mark sent (no retry churn on an empty
      // registry) — disclosed in the header.
      sentOutboxIds.push(row.outbox_id);
      continue;
    }
    const tally = { row, ok: 0, fail: 0 };
    tallies.push(tally);
    for (const recipient of recipients) {
      // Title is selected PER TOKEN: the device's own locale picks the
      // map (null/unknown → en), the type picks the string (unmapped →
      // the brand fallback).
      const title =
        TITLES[recipient.locale === "ar" ? "ar" : "en"]?.[n.type] ??
        FALLBACK_TITLE;
      sendTasks.push(async () => {
        const result = await sendToFcm(accessToken, projectId, {
          token: recipient.token,
          notification: { title },
          data: {
            notification_id: String(row.notification_id),
            type: String(n.type),
            payload: JSON.stringify(n.payload ?? {}),
          },
        });
        if (result.ok) {
          tally.ok++;
        } else if (result.dead) {
          deadTokens.add(recipient.token); // self-healing registry
        } else {
          tally.fail++;
        }
      });
    }
  }
  // Chunked fan-out: at most 10 FCM sends in flight (hand-rolled, no new
  // deps); each chunk completes before the next starts.
  for (let i = 0; i < sendTasks.length; i += 10) {
    await Promise.all(sendTasks.slice(i, i + 10).map((send) => send()));
  }
  for (const { row, ok, fail } of tallies) {
    if (ok > 0) {
      sentOutboxIds.push(row.outbox_id);
    } else if (fail > 0) {
      failedRows++; // all sends failed non-404 — stays pending, retry next invoke
    } else {
      // every token was dead (registry self-heals below); the
      // notification is undeliverable on this device set — mark sent
      sentOutboxIds.push(row.outbox_id);
    }
  }

  if (sentOutboxIds.length > 0) {
    const { error: markErr } = await supabase
      .from("push_outbox")
      .update({ sent_at: now })
      .in("id", sentOutboxIds);
    if (markErr) {
      console.error("mark-sent failed:", markErr.message);
      return json(cors, { error: "mark_sent_failed" }, 500);
    }
  }
  const deadList = [...deadTokens];
  for (let i = 0; i < deadList.length; i += 100) {
    const { error: delErr } = await supabase
      .from("fcm_tokens")
      .delete()
      .in("token", deadList.slice(i, i + 100));
    if (delErr) {
      console.error("token self-heal delete failed:", delErr.message);
    }
  }

  return json(cors, { sent: sentOutboxIds.length, failed: failedRows }, 200);
});
