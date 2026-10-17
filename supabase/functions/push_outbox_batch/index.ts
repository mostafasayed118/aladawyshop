import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { BASE_ALLOW_HEADERS, BASE_ALLOW_METHODS, corsHeaders, guardPost, json, readJsonObject, serviceRoleClient, UUID_RE, verifyUserJwt } from "../_shared/http.ts";

// push_outbox_batch: the write target for the sync outbox (sync-design §6).
// Contract with DioSyncTransport (adawy_core):
//   headers: Authorization: Bearer <user JWT> (gateway verify_jwt=true),
//            X-Company-ID: <company_id>, Idempotency-Key: <outbox row key>
//   body:    the outbox row payload — { type: 'create_quote', quote_id, ... }
//   2xx:     { server_id: string, server_updated_at: number }
// Failure classes (the client maps them): 408/429/5xx/no-status = retryable;
// other 4xx = final. A 2xx with an unreadable body is final too, so the
// success shape below is EXACTLY what the transport parses.
//
// v11 (TASK 30) — DUAL SHAPE, same endpoint/headers/limiter (one hit per
// request either way):
//   - OBJECT body → the legacy single-row path below, VERBATIM (v10).
//   - ARRAY body  → BATCH path (TASK 27/28 contract, PM-approved): ONE call
//     to public.push_create_quote_batch (per-row autonomy in SQL — a bad row
//     never rolls back siblings), answering 200 ALWAYS for a structurally
//     valid array with per-row verdicts in REQUEST ORDER:
//         [{ key, ok, server_id, server_updated_at, error, retryable }, ...]
//     Correlation is BY `key` (the row's idempotency key, carried in the
//     body) — NEVER by index. The Idempotency-Key HEADER is NOT required in
//     batch mode; keys ride in the body.
//   - Row error classification (TS-side — SQL stays verdict-neutral):
//     invalid_lines / unknown_product:* / invalid_coupon[:*] /
//     invalid_delivery / company_mismatch / not_a_member / missing_key /
//     invalid_row = FINAL (the payload can never succeed on retry);
//     anything else = RETRYABLE (transient).
//   - ORDER CHANGE vs v10 (documented): the legacy `missing_idempotency_key`
//     400 now runs AFTER auth/membership (it moved into the legacy branch).
//     A request with neither header nor session now answers 401 — same
//     non-retryable class for the client; real clients always send both.
//
// v12 (S-SEC, 2026-10-01):
//   - OWNER STAMPING: payload.user_id is OVERWRITTEN with the verified JWT
//     sub before every RPC call (batch rows + legacy body) — the
//     client-stamped value is an ignored input now, so attribution can no
//     longer be forged by the payload.
//   - ROW-ERROR SANITIZING: the batch RPC returns raw `sqlerrm` per row —
//     contract tokens pass through verbatim, `unknown_product:<code>` keeps
//     its FINAL contract with the code token sanitized to
//     [A-Za-z0-9_-]{1,64}, and EVERYTHING ELSE collapses to the generic
//     `batch_failed` (retryable — the safe direction). Postgres error text
//     never reaches the client.
//
// v13 (T2a, 2026-10-06): per-line note (optional free text, ≤280 chars).
//   - LEGACY path: `note` is optional per line; present-and-longer → the
//     same `invalid_lines` 422 FINAL class as the other line rules. A JSON
//     null (the Dart builder ALWAYS emits the key, null when empty — MNT-09)
//     and an absent key both pass. Same sanitization posture as the rest of
//     this file: length cap only, NO charset/trim transformation — the note
//     reaches the SQL writer verbatim.
//   - BATCH path: rows pass through verbatim; the SQL writer enforces the
//     same cap/type rules and answers the per-row `invalid_lines` verdict.
//
// v14 (CORE-SERVER, 2026-10-06): coupon + delivery — OPTIONAL keys only
// (MNT-09: legacy payloads behave exactly as v13; nothing existing is
// re-read or re-ruled).
//   - `coupon` (string, optional): the QUOTE-level coupon code. Format is
//     validated TS-side in the LEGACY path (sanitized token charset
//     [A-Za-z0-9_-]{1,64}) → `invalid_coupon` 422 FINAL; REGISTRY validity
//     (unknown/expired/soft-deleted) is the SQL writer's verdict — it
//     raises `invalid_coupon:<code>` per row, which sanitizeRowError
//     passes through FINAL with the code token sanitized to the same
//     charset (mirrors unknown_product). Bare `invalid_coupon` (malformed,
//     nothing echoed) is FINAL too. In batch mode TS does NOT pre-validate
//     the key — the SQL verdict per row is the single source.
//   - `delivery_address` / `delivery_slot` (string, optional, QUOTE-level):
//     the exact v13 note contract — null/absent pass, non-string or >280
//     chars → `invalid_delivery` 422 FINAL (legacy) / per-row verdict
//     (batch). Stored verbatim beyond the cap.
//   - `delivery_fee` / any client-stamped discount are NOT contract keys:
//     the SQL writer ignores them (totals + discount are server-derived).
//   - Totals recompute with discount: the SQL writer keeps total_retail/
//     total_wholesale GROSS and writes discount_amount separately
//     (least(coupon.amount, chosen-tier gross)) — the net = gross −
//     discount is derived at read time; the wire success shape is
//     UNCHANGED (server_id + server_updated_at only).
//
// v15 (B10-1, 2026-10-06): customer identity — OPTIONAL QUOTE-level keys
//   `customer_name` / `customer_phone` (string, optional): the exact v13
//   note contract — null/absent pass, non-string or >280 chars →
//   `invalid_customer` 422 FINAL (legacy path pre-validates with the same
//   validDeliveryText helper; batch path relies on the SQL verdict per
//   row). `invalid_customer` is added to FINAL_ROW_ERROR +
//   CONTRACT_ROW_ERROR so a bad row parks terminally instead of
//   retry-looping as `batch_failed`. Stored verbatim beyond the cap
//   (SQL 20261006000010).
//
// v16 (B11-6, 2026-10-06): update_quote — quote-level EDIT (customer_name /
//   customer_phone / delivery_address / delivery_slot ONLY; lines, totals
//   and the coupon are NOT writable — the money stays frozen, line edits
//   belong to the reorder flow).
//   - BATCH path: push_create_quote_batch goes v2 — the SQL dispatcher picks
//     the per-row writer by `payload->>'type'` ('create_quote' → the frozen
//     create writer, 'update_quote' → public.push_update_quote, anything
//     else → per-row `unsupported_type`). Two NEW FINAL verdicts join BOTH
//     regexes below: `quote_not_editable` (unknown quote / wrong company /
//     status progressed past 'sent' / couponed quote — the SQL editor's
//     single collapse token) and `unsupported_type` (an unknown payload
//     type can never succeed on retry — parking beats retry-looping).
//   - LEGACY path: `type: 'update_quote'` now routes to push_update_quote.
//     Validation SHARED with create: quote_id (uuid), company_id,
//     delivery/customer texts (same helpers). tier/total/lines/coupon are
//     create-only keys — an update body skips their checks (the SQL writer
//     ignores them). Same 2xx success shape (server_id + server_updated_at).
//
// v17 (E4-PERLINE, 2026-10-12): per-line tier — OPTIONAL per-line key in
//   the exact posture of the v13 note: absent/null pass (legacy lines
//   keep working); a PRESENT value must be EXACTLY 'retail' |
//   'wholesale' — anything else fails validLine → the SAME `invalid_lines`
//   422 FINAL class (FOLDED — no new verdict token; FINAL_ROW_ERROR /
//   CONTRACT_ROW_ERROR and the Dart finalRowError are UNCHANGED). The
//   batch path still passes rows verbatim — the SQL writer
//   (20261012090000) enforces the same enum per line and stores the
//   RESOLVED concrete snapshot tier. The Dart builder ALWAYS emits the
//   key with a concrete value (B4), so the legacy + batch shapes stay
//   single-shape. Mixed carts (retail + wholesale lines in one quote)
//   are SUPPORTED from v17 on — the quote-level `tier`/`total` keys stay
//   the submit default (B5); the notification total is the per-quote
//   snapshot sum (server side, B6).
//
// Idempotency: one Idempotency-Key = ONE operation (legacy); in batch mode
// one in-body key = one row, deduped server-side on `quotes.id` (the frozen
// RPC) — resends echo the ORIGINAL row, never 409. `quotes.id` (the client
// PK, race-free inside push_create_quote) dedupes and the caller gets the
// ORIGINAL row — a 409 would mark an already-committed operation as
// terminally failed on the client.
//
// Routing: `type` picks the operation (legacy): 'create_quote' → the frozen
// create writer, 'update_quote' → push_update_quote (v16, B11-6); further
// ops (delete_quote, ...) join as new branches.
//
// Hardening (remediation 1.1 + 1.3, SEC-03/SEC-06/SEC-10; TASK 2 P1 + BUG):
// - The user id is VERIFIED via `auth.getUser(jwt)` against the Auth server —
//   the old raw-base64 `decodeJwtSub` accepted any self-signed token shape.
// - CORS origins are pinned in `_shared/http.ts` (no more `*`).
// - Body is capped at 64 KB before parsing (batch included: the byte cap is
//   the batch's real size bound; the client chunks at 20 rows / 48 KB).
// - Per-IP rate limit: 600 pushes / hour -> 429 + Retry-After. AUD7-3
//   (audit #7 perf fix): the old 30/hour false-429'd NAT'd multi-device
//   shops mid-hour — send-push's old 30/hour already broke its cron once
//   (2C-4; see its comment). chat-send's sibling budget is 30/MINUTE for
//   one-message requests, so 600/hour for 20-row batched requests keeps a
//   conservative shield well under it. Callers are authenticated sync
//   clients (gateway verify_jwt + in-body getUser).
// - RPC validation errors (incl. `invalid_lines`) answer 422 FINAL — a 500
//   would burn 10 outbox retries on a payload that can never succeed.

// C1: this fn's CORS allow-list is the shared base + its TWO extra headers
// (idempotency-key, x-company-id) — composed from BASE so the final string
// stays byte-identical to the pre-hoist contract.
const ALLOW_HEADERS =
  `${BASE_ALLOW_HEADERS}, idempotency-key, x-company-id`;
const ALLOW_METHODS = BASE_ALLOW_METHODS;

interface Line {
  code: string;
  qty: number;
  price: number;

  // T2a (v13): optional per-line free text. The Dart builder ALWAYS emits
  // the key (null when empty — MNT-09), so both `undefined` and `null` pass;
  // a present string must be ≤280 chars (else `invalid_lines` 422 FINAL).
  // No trimming/charset rules — same posture as the rest of this file.
  note?: string | null;

  // v17 (E4-PERLINE): optional per-line tier. The Dart builder ALWAYS emits
  // the key with a CONCRETE value (B4); absent/null still pass (legacy
  // lines). A present value must be exactly 'retail' | 'wholesale' —
  // anything else fails validLine → `invalid_lines` 422 FINAL (FOLDED).
  tier?: string | null;
}

const MAX_NOTE_LENGTH = 280;

const validNote = (n: unknown): boolean =>
  n === undefined || n === null ||
  (typeof n === "string" && n.length <= MAX_NOTE_LENGTH);

// v17 (E4-PERLINE): the per-line tier enum — exact strings only (matches
// the SQL check constraint + the resolved-snapshot semantics).
const validTier = (t: unknown): boolean =>
  t === undefined || t === null ||
  t === "retail" || t === "wholesale";

// v14: QUOTE-level delivery texts ride the SAME contract as the note —
// null/absent pass, present string ≤280 chars (no charset/trim rules).
// v15: customer_name/customer_phone reuse the SAME helper.
const MAX_DELIVERY_LENGTH = 280;

const validDeliveryText = (v: unknown): boolean =>
  v === undefined || v === null ||
  (typeof v === "string" && v.length <= MAX_DELIVERY_LENGTH);

// v14: the coupon code token — the ONLY shape a coupon may take on the
// wire (same sanitized charset the SQL registry enforces at rest). Format
// failures FINAL without echoing the value.
const COUPON_TOKEN_RE = /^[A-Za-z0-9_-]{1,64}$/;

const validLine = (l: unknown): l is Line =>
  !!l && typeof l === "object" &&
  typeof (l as Line).code === "string" && (l as Line).code.trim() !== "" &&
  Number.isInteger((l as Line).qty) && (l as Line).qty > 0 &&
  typeof (l as Line).price === "number" && (l as Line).price > 0 &&
  validNote((l as Line).note) &&
  validTier((l as Line).tier);

// ── Batch path (v11, TASK 30) ─────────────────────────────────────────────

type RpcClient = {
  rpc: (
    fn: string,
    args: Record<string, unknown>,
  ) => PromiseLike<{ data: unknown; error: { message: string } | null }>;
};

interface BatchRowVerdict {
  key: string;
  ok: boolean;
  server_id: string | null;
  server_updated_at: number | null;
  error: string | null;
  retryable: boolean;
}

// FINAL row errors = validation verdicts (SQL P0001 messages verbatim +
// this function's own row-envelope errors). Anything else is transient.
// v16 (B11-6): `quote_not_editable` (SQL editor's collapse token) +
// `unsupported_type` (batch dispatcher, unknown payload type) join — both
// can never succeed on retry.
const FINAL_ROW_ERROR =
  /^(invalid_lines|unknown_product:|invalid_coupon:|invalid_coupon|invalid_delivery|invalid_customer|quote_not_editable|company_mismatch|not_a_member|missing_key|invalid_row|invalid_batch|unsupported_type)/;

const badRow = (key: string, error: string): BatchRowVerdict => ({
  key,
  ok: false,
  server_id: null,
  server_updated_at: null,
  error,
  retryable: !FINAL_ROW_ERROR.test(error),
});

// v12: the batch wrapper returns `sqlerrm` VERBATIM per row
// (20261003000005:64) — arbitrary Postgres error text must never reach the
// client. Whitelist style mirrors the legacy path below: exact contract
// tokens pass; `unknown_product:<code>` and `invalid_coupon:<code>` (v14)
// keep their FINAL contracts with the code token sanitized to
// [A-Za-z0-9_-]{1,64}; everything else → `batch_failed` (RETRYABLE by
// FINAL_ROW_ERROR — only KNOWN-final strings may park a row terminally, so
// the generic token must stay retryable).
const CONTRACT_ROW_ERROR =
  /^(invalid_lines|company_mismatch|not_a_member|missing_key|invalid_row|invalid_batch|invalid_coupon|invalid_delivery|invalid_customer|quote_not_editable|unsupported_type)$/;

const sanitizeRowError = (raw: string): string => {
  if (CONTRACT_ROW_ERROR.test(raw)) return raw;
  for (const prefix of ["unknown_product:", "invalid_coupon:"]) {
    if (raw.startsWith(prefix)) {
      const code = raw.slice(prefix.length)
        .replace(/[^A-Za-z0-9_-]/g, "")
        .slice(0, 64);
      // Keep the prefix even for a code that sanitizes to nothing — the
      // prefix is the client's FINAL class; dropping it would turn a
      // permanently-invalid row into a retry loop.
      return `${prefix}${code || "_"}`;
    }
  }
  return "batch_failed";
};

async function pushBatchRows(
  supabase: RpcClient,
  cors: Record<string, string>,
  companyId: string,
  sub: string,
  rows: unknown[],
): Promise<Response> {
  // Structurally valid array, zero rows: the client engine never sends one
  // (empty eligibility returns before any transport call). Answer the same
  // FINAL envelope class the SQL would — there is nothing to retry.
  if (rows.length === 0) return json(cors, { error: "invalid_batch" }, 422);

  // Minimal per-row envelope validation — NO early exit: every broken row
  // becomes its own verdict and the rest of the batch continues.
  const verdicts: (BatchRowVerdict | null)[] = [];
  const rpcRows: { key: string; payload: Record<string, unknown> }[] = [];
  for (const row of rows) {
    if (!row || typeof row !== "object" || Array.isArray(row)) {
      verdicts.push(badRow("", "invalid_row"));
      continue;
    }
    const rec = row as Record<string, unknown>;
    const key = typeof rec.key === "string" ? rec.key.trim() : "";
    if (!key) {
      verdicts.push(badRow("", "missing_key"));
      continue;
    }
    if (!rec.payload || typeof rec.payload !== "object" || Array.isArray(rec.payload)) {
      verdicts.push(badRow(key, "invalid_row"));
      continue;
    }
    verdicts.push(null); // filled from the RPC result — BY KEY, never by index
    rpcRows.push({
      key,
      // v12 owner stamping: the verified JWT sub overwrites whatever the
      // client stamped — payload.user_id is an ignored input now.
      payload: { ...(rec.payload as Record<string, unknown>), user_id: sub },
    });
  }

  if (rpcRows.length > 0) {
    const { data, error } = await supabase.rpc("push_create_quote_batch", {
      p_company_id: companyId,
      p_batch: rpcRows.map((r) => ({ idempotency_key: r.key, payload: r.payload })),
    });
    if (error) {
      // The batch RPC itself failed (connection/permission/schema) — no row
      // has a known verdict, so every RPC row is RETRYABLE.
      console.error("push_create_quote_batch failed:", error.message);
      let i = 0;
      for (; i < verdicts.length; i++) {
        if (verdicts[i] === null) verdicts[i] = badRow(rpcRows.shift()!.key, "batch_failed");
      }
    } else {
      const byKey = new Map<string, Record<string, unknown>>();
      if (Array.isArray(data)) {
        for (const r of data as Record<string, unknown>[]) {
          byKey.set(String(r.idempotency_key), r);
        }
      }
      let i = 0;
      for (; i < verdicts.length; i++) {
        if (verdicts[i] !== null) continue;
        const key = rpcRows.shift()!.key;
        const got = byKey.get(key);
        if (!got) {
          // Contract gap: a submitted row got no verdict back. Resending is
          // safe (per-row dedup), so RETRYABLE — never silently acked.
          verdicts[i] = badRow(key, "missing_row_verdict");
          continue;
        }
        const err = typeof got.error === "string" ? got.error : null;
        if (err) {
          // v12: raw sqlerrm is sanitized before it leaves the server.
          verdicts[i] = badRow(key, sanitizeRowError(err));
          continue;
        }
        verdicts[i] = {
          key,
          ok: true,
          server_id: got.server_id == null ? null : String(got.server_id),
          server_updated_at: got.server_updated_at == null
            ? null
            : Number(got.server_updated_at),
          error: null,
          retryable: false,
        };
      }
    }
  }

  return json(cors, verdicts, 200);
}

Deno.serve(async (req: Request) => {
  const guarded = await guardPost(req, {
    // AUD7-3: raised 30 -> 600/hour (see the hardening note at the top).
    namespace: "push-outbox-batch", limit: 600, windowMs: 60 * 60_000,
    allowHeaders: ALLOW_HEADERS, allowMethods: ALLOW_METHODS,
  });
  if (guarded !== null) return guarded;
  const cors = corsHeaders(req, ALLOW_HEADERS, ALLOW_METHODS);

  const companyId = req.headers.get("x-company-id") ?? "";
  if (!companyId) return json(cors, { error: "missing_company_id" }, 400);

  const auth = req.headers.get("authorization") ?? "";
  if (!auth.toLowerCase().startsWith("bearer ")) {
    return json(cors, { error: "unauthorized" }, 401);
  }
  const jwt = auth.slice(7).trim();
  if (!jwt) return json(cors, { error: "unauthorized" }, 401);

  // SEC-03: verify the JWT against the Auth server. A forged `sub` can no
  // longer reach the membership check below.
  const sub = await verifyUserJwt(jwt, cors);
  if (sub instanceof Response) return sub;

  const supabase = serviceRoleClient();

  // Membership + role mirror the RLS quotes_insert policy exactly
  // (admin/manager/worker; viewer denied) — the service_role client bypasses
  // RLS, so the check the policies would do is done HERE.
  const { data: mem, error: memErr } = await supabase
    .from("user_companies")
    .select("role")
    .eq("user_id", sub)
    .eq("company_id", companyId)
    .maybeSingle();
  if (memErr) {
    console.error("membership lookup failed:", memErr.message);
    return json(cors, { error: "membership_check_failed" }, 500);
  }
  if (!mem) return json(cors, { error: "not_a_member" }, 403);
  if (mem.role === "viewer") return json(cors, { error: "viewer_denied" }, 403);

  const parsed = await readJsonObject(req, 64 * 1024, cors);
  if (parsed instanceof Response) return parsed;
  const value = parsed;

  // v11 dual shape (TASK 30): array = batch (per-row verdicts, 200 always);
  // object = the legacy single-row path below, VERBATIM.
  if (Array.isArray(value)) {
    return pushBatchRows(supabase, cors, companyId, sub, value);
  }

  // ── Legacy single-row path (v10 verbatim; keys in the HEADER) ────────────

  const body = value as Record<string, unknown>;
  const idemKey = req.headers.get("idempotency-key") ?? "";
  if (!idemKey) return json(cors, { error: "missing_idempotency_key" }, 400);

  // v16 (B11-6): both types ride the legacy path — validation below splits
  // on the type; the RPC call picks the writer by it.
  if (body.type !== "create_quote" && body.type !== "update_quote") {
    return json(cors, { error: "unsupported_type" }, 422);
  }

  // Payload validation — every 422 here is FINAL on the client (the payload
  // will never succeed on retry, so burning outbox attempts is wrong).
  if (typeof body.quote_id !== "string" || !UUID_RE.test(body.quote_id)) {
    return json(cors, { error: "invalid_quote_id" }, 422);
  }
  if (body.company_id !== companyId) {
    return json(cors, { error: "company_mismatch" }, 422);
  }

  // Create-only keys: tier + total + lines shape the row the first time.
  // An update body skips them entirely — the SQL editor ignores these keys
  // and leaves the money + items untouched (B11-6 scope).
  if (body.type === "create_quote") {
    if (body.tier !== "retail" && body.tier !== "wholesale") {
      return json(cors, { error: "invalid_tier" }, 422);
    }
    if (typeof body.total !== "number" || !(body.total > 0)) {
      return json(cors, { error: "invalid_total" }, 422);
    }
    if (!Array.isArray(body.lines) || body.lines.length === 0 ||
        !body.lines.every(validLine)) {
      return json(cors, { error: "invalid_lines" }, 422);
    }
  }

  // v14 (CORE-SERVER): optional QUOTE-level coupon + delivery keys. The
  // coupon is format-checked ONLY here — registry validity (unknown/
  // expired) is the SQL writer's verdict, arriving back through
  // sanitizeRowError as `invalid_coupon:<code>` 422 FINAL. Delivery texts
  // mirror the v13 note contract exactly.
  if (body.coupon !== undefined && body.coupon !== null &&
      (typeof body.coupon !== "string" || !COUPON_TOKEN_RE.test(body.coupon))) {
    return json(cors, { error: "invalid_coupon" }, 422);
  }
  if (!validDeliveryText(body.delivery_address) ||
      !validDeliveryText(body.delivery_slot)) {
    return json(cors, { error: "invalid_delivery" }, 422);
  }

  // v15 (B10-1): customer identity — same helper, same FINAL class.
  if (!validDeliveryText(body.customer_name) ||
      !validDeliveryText(body.customer_phone)) {
    return json(cors, { error: "invalid_customer" }, 422);
  }

  // v12 owner stamping: the verified JWT sub overwrites whatever the client
  // stamped — attribution is decided by the server, never the payload.
  body.user_id = sub;

  // v16 (B11-6): the type picks the SQL writer.
  const rpcFn = body.type === "update_quote"
    ? "push_update_quote"
    : "push_create_quote";
  const { data, error } = await supabase.rpc(rpcFn, {
    p_company_id: companyId,
    p_payload: body,
  });
  if (error) {
    // Every raise inside push_create_quote is a validation verdict
    // (company_mismatch / invalid_lines / unknown_product:* /
    // invalid_coupon[:*] / invalid_delivery / invalid_customer /
    // not_a_member): 422 FINAL, never 500 — a 500 would retry a doomed
    // payload 10x.
    // v12: the echoed message goes through the same sanitizer as the batch
    // path — the unknown_product code token is whitelisted-charset-safe and
    // raw sqlerrm never leaves (anything unclassified = push_failed 500).
    const sanitized = sanitizeRowError(error.message);
    if (sanitized !== "batch_failed") {
      return json(cors, { error: sanitized }, 422);
    }
    console.error("push RPC failed:", error.message);
    return json(cors, { error: "push_failed" }, 500);
  }

  const row = Array.isArray(data) ? data[0] : data;
  if (!row?.server_id || row?.server_updated_at == null) {
    console.error("unexpected rpc shape:", JSON.stringify(data));
    return json(cors, { error: "push_failed" }, 500);
  }
  return json(cors,
    {
      server_id: String(row.server_id),
      server_updated_at: Number(row.server_updated_at),
    },
    200,
  );
});
