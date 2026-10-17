# CONTRACTS  Push Payloads, Verdict Tokens, RPC Inventory, Quote Fields, CSV

Purpose: Pin the wire contracts (payload versions, verdict mirrors, RPC posture, quote fields, CSV headers) with zero drift.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. Push-payload versions (push_outbox_batch contract v16)

1. Read the versioned contract comments in `supabase/functions/push_outbox_batch/index.ts` before touching any payload key:
   - v11: dual shape (object = legacy single-row; array = batch with per-row `{key, ok, server_id, server_updated_at, error, retryable}`, correlation BY `key`).
   - v12: owner stamping (`payload.user_id` overwritten with JWT sub) + row-error sanitizing (contract tokens pass verbatim, `unknown_product:<code>` sanitized, else `batch_failed` retryable).
   - v13: per-line `note` optional (null/absent pass; non-string or over-cap is `invalid_lines` FINAL).
   - v14: quote-level optional `coupon`, `delivery_address`, `delivery_slot` (MNT-09: absent/null behave identically; server owns fee/discount, totals stay gross + `discount_amount`).
   - v15 (B10-1): `invalid_customer` FINAL. v16 (B11-6): `quote_not_editable` + `unsupported_type` FINAL; batch dispatcher routes `update_quote` rows to `push_update_quote`.
2. Apply the payload-contract rule on any shop push change: update THREE places in ONE commit (TS contract comments + version bump, Dart builder `quote_service.dart`, golden fixture `push_payload_golden_test.dart`).
3. Verify the golden fixture pins the exact key set, snake_case names, value types, and the ONE-total convention (`apps/shop_app/test/push_payload_golden_test.dart`).

## 2. Three-mirror verdict-token rule (TS x2 + Dart)

1. Classify row errors ONLY through these three mirrors; update all three in one task when adding a FINAL token:
   - `FINAL_ROW_ERROR` in `supabase/functions/push_outbox_batch/index.ts:233-234,242` (batch vs legacy classifier; non-match = retryable).
   - `CONTRACT_ROW_ERROR` + `sanitizeRowError` in `supabase/functions/push_outbox_batch/index.ts:253-270` (only known-final strings park terminally; SQL `sqlerrm` otherwise collapses to retryable `batch_failed`).
   - `DioSyncTransport.finalRowError` in `packages/adawy_core/lib/src/sync/sync_transport.dart:240` (exact Dart mirror; local classification does not trust the wire `retryable` flag).
2. Current FINAL set (v16): `invalid_lines`, `unknown_product:`, `invalid_coupon:` / `invalid_coupon`, `invalid_delivery`, `invalid_customer`, `quote_not_editable`, `company_mismatch`, `not_a_member`, `missing_key`, `invalid_row`, `invalid_batch`, `unsupported_type`.
3. Assert verdicts ONLY through the real engine path (`pushBatch` to `BatchRowOutcome`: `error` = verdict string, `retryable` false for FINAL). The legacy single-op `transport.push` surfaces a generic Dio message without the verdict.

## 3. RPC inventory (name, file, verify_jwt, RLS posture)

| RPC / function | File | `verify_jwt` | Posture |
|---|---|---|---|
| `push_outbox_batch` | `supabase/functions/push_outbox_batch/index.ts` | `true` (`supabase/config.toml:16-18`) | User JWT + `X-Company-ID` + idempotency key; membership/company checks server-side (`company_mismatch` / `not_a_member` FINAL); success `{server_id, server_updated_at}` |
| `pack-quote` | `supabase/functions/pack-quote/index.ts` | `true` (`supabase/config.toml:20-22`) | App sends publishable key as Bearer; `pack_quotes` RLS on, zero anon policies, service_role-only writes (intentional); 5/hour/IP limit, 16 KB cap, honeypot `website` |
| `pack-contact` | `supabase/functions/pack-contact/index.ts` | `true` (`supabase/config.toml:24-26`) | Same guest-PII pattern; `pack_contact_messages` RLS on, zero policies; mock-parity validation only |
| `print-quote` | `supabase/functions/print-quote/index.ts` | `true` (`supabase/config.toml:28-30`) | Structural mirror of pack-quote; `print_quotes` RLS on, zero write policies, service_role writes; payload v1 three-places rule |
| `chat-send` | `supabase/functions/chat-send/index.ts` | `true` (`supabase/config.toml:32-34`) | Customer send path; customers have NO messages/conversations INSERT policy by design; function validates membership/closed/body/uuid and writes with service_role |
| `send-push` | `supabase/functions/send-push/index.ts` | `true` (`supabase/config.toml:36-38`) | Claim-send-mark via `claim_push_outbox`; service_role-only authorization (user JWTs answer 403 until the credential bridge lands); invocation-driven, no cron in-task |
| `delete-account` | `supabase/functions/delete-account/index.ts` | `true` (`supabase/config.toml:44-46`) | Self-service deletion; deletion target = the verified JWT sub ONLY (client identity never trusted); 3/hour/IP limit |

Gateway source of truth is `supabase/config.toml:16-46` (all seven `verify_jwt = true`). CORS origins are pinned in `supabase/functions/_shared/http.ts` (never `*`; localhost dev origins are opt-in via `ALLOW_LOCALHOST_ORIGINS` — AUD7-1).

## 4. Quote/checkout field contract (present vs page-local-only)

1. `create_quote` payload keys (always emitted, null when absent for the MNT-09 stable key-set): `type`, `quote_id`, `company_id`, `user_id`, `tier`, `total` (ONE total, the chosen tier; never a retail/wholesale pair), `coupon`, `delivery_address`, `delivery_slot`, `customer_name`, `customer_phone`, `lines[]` each `{code, qty, price, note}` (note always emitted, null when empty).
2. `update_quote` payload keys (quote-level ONLY): `type`, `quote_id`, `company_id`, `user_id`, `customer_name`, `customer_phone`, `delivery_address`, `delivery_slot`. Lines/totals/coupon are frozen; the server leaves `quote_items` and money columns untouched, accepting edits only while `status='sent'` with no coupon (else FINAL `quote_not_editable`, race-safe single conditional UPDATE).
3. Page-local-only keys (no contract change): checkout `email` / `business` / `notes` / `payment` stay on the page; `delivery_fee` and client-stamped discounts are never accepted (server derives them).
4. Caps enforced both sides: per-line `note` and each delivery/customer text ≤ 280 chars (oversize blocks submit locally and answers FINAL server-side).

## 5. CSV header stability rule

1. Build history CSV ONLY through the public builder:
   ```dart
   buildQuotesCsv(quotes: quotes, items: items, products: shelf)
   ```
   (`apps/shop_app/lib/features/quote/services/quote_csv.dart:15-26`).
2. Headers are stable English tokens, newest-first rows:
   ```
   id,date,customer_name,customer_phone,tier,status,items,total
   ```
3. Localize nothing in the header row; data values stay verbatim. Escape via RFC-4180 (`_csvCell`: quote cells carrying comma/quote/newline, double inner quotes). Test escaping through the PUBLIC builder with a comma+quote cell; never mirror the private helper in tests.
4. Share via the temp-file pattern (`shareQuotesCsvFile`); fire-and-forget under FakeAsync (unmocked `getTemporaryDirectory` channel stalls otherwise).

## Source index

| Fact | Source |
|---|---|
| Payload v11-v16 comments + dispatcher | `supabase/functions/push_outbox_batch/index.ts:14-120,480-482` |
| FINAL + CONTRACT regexes + sanitize | `supabase/functions/push_outbox_batch/index.ts:233-234,253-270` |
| Dart third mirror | `packages/adawy_core/lib/src/sync/sync_transport.dart:240,366` |
| Create/update builders + caps | `apps/shop_app/lib/features/quote/services/quote_service.dart:129-134,234-267,315-323,346-358`, `apps/shop_app/lib/features/quote/services/quote_service.dart:70` |
| Golden fixture v16 + one-total | `apps/shop_app/test/push_payload_golden_test.dart:11-28` |
| Payload three-places rule | `AGENTS.md:566-571` |
| Verdict three-mirror rule | `AGENTS.md:527-532` |
| Gateway verify_jwt x7 | `supabase/config.toml:16-46` |
| Guest-PII hardening (5/hour, 16 KB, honeypot) | `supabase/functions/pack-quote/index.ts:7-20`, `supabase/functions/pack-contact/index.ts:1-20`, `supabase/functions/print-quote/index.ts:1-25` |
| Chat/send-push posture | `supabase/functions/chat-send/index.ts:1-30`, `supabase/functions/send-push/index.ts:1-30` |
| Print payload v1 three-places | `apps/print_app/lib/shared/domain/print_quote_payload.dart:3-14` |
| Pack route/reference | `apps/pack_app/lib/features/builder/data/pack_api_client.dart` |
| CSV headers + escaping | `apps/shop_app/lib/features/quote/services/quote_csv.dart:11-26,63-71` |
| Checkout page-local fields | `E:\adawy_work\docs\remediation-plan.md` (2026-10-08 SHOP-F1 close-out) |

## Do NOT

- Do NOT add a payload key without the three-places commit (TS + Dart + golden + version bump).
- Do NOT add a FINAL token to fewer than three mirrors.
- Do NOT trust the wire `retryable` flag or the legacy `push` message for verdict UX; use `pushBatch` outcomes.
- Do NOT localize CSV headers or accept `delivery_fee` from the client.
- Do NOT send the `website` honeypot from any client.
