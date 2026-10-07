# PASSKEY-AUTH — Passkey sign-in for shop_app (design spec)

Date: 2026-10-07 | Owner-approved in chat (4 decisions + design + dep grant)
Status: APPROVED — implementation via the campaign flow (PM prompt → executor → PM gates)

## Ratified decisions (owner, 2026-10-07)

1. **Role**: passkey = an ADDITIONAL sign-in method alongside the password
   grant. Password stays for first sign-in / new devices. No full
   passwordless migration.
2. **Gate bypass**: passkey sign-in lands a FULL session immediately —
   the local 4-layer gate (OTP → pattern → biometric) is SKIPPED, because
   the WebAuthn ceremony itself performs user verification (device
   biometric/PIN) and the server verifies the signature cryptographically.
   Documented as intentional asymmetry with the password path (P3 semantics
   apply to the password grant only).
3. **Scope**: shop_app ONLY for the first increment. The implementation
   lives in `packages/adawy_auth` (shared, serves ≥2 apps rule satisfied —
   pack/print/group adopt later with a one-line wiring each).
4. **RP ID = `aladawyshop.com`** — IRREVERSIBLE: passkeys are cryptographically
   bound to it; changing it later invalidates every enrolled passkey. The
   domain must serve the platform attestation files over HTTPS (§7).

## Architecture

### Backend (Supabase Auth, experimental passkeys)

- `supabase/config.toml` gains:
  ```toml
  [auth.passkey]
  enabled = true

  [auth.webauthn]
  rp_display_name = "Adawy"
  rp_id = "aladawyshop.com"
  rp_origins = ["android:apk-key-hash:<base64url SHA-256 of the shop signing cert>"]
  ```
  (Android first — iOS origin/entitlements deferred, 2C-2 precedent.)
- Applied to the cloud via CLI config push, then **behavioral probe**:
  `POST /auth/v1/passkeys/authentication/options` (apikey header only)
  must return 200 + `challenge_id`. A `passkey_disabled` error = config
  did not land.
- The four two-step REST endpoints (verify exact paths at probe time —
  the doc names `/auth/v1/passkeys/{registration,authentication}/{options,verify}`):
  - registration options/verify — require a real user JWT (authed user).
  - authentication options — anon (apikey only); authentication verify —
    returns the session JSON (same shape as the password grant).

### Client (packages/adawy_auth)

- **House DI seam**: `PasskeyAuthenticator` abstract interface — the real
  implementation wraps the `passkeys` plugin (Corbado, Android+iOS);
  tests inject a fake. ZERO platform channels in the test suite.
- `SupabaseAuthClient` (thin Dio wrapper, house pattern) gains the four
  passkey calls; no supabase_flutter, no gotrue SDK (deliberate).
- `AuthRepository`:
  - `registerPasskey(...)` — for a signed-in user (settings surface).
  - `signInWithPasskey(...)` — anon → options → ceremony → verify →
    session persisted DIRECTLY to secure storage (`saveSupabaseSession`),
    `setOtpVerified(true)` — full session, gate skipped (decision 2).
- New `AuthErrorCode`s: `passkeyUnsupported`, `passkeyCancelled`,
  `passkeyFailed` — stable tokens, localized via `auth_error_l10n`
  (no backend text reaches UI, audit-2026-10-04 convention).

### shop_app

- Login page: a "الدخول ببصمة الجهاز / Passkey" button — visible only when
  the injected `PasskeyAuthenticator` reports support.
- Settings: "إضافة Passkey" entry for the current session.
- New l10n keys AR/EN with the parity pin bumped (l10n-parity discipline).

## Phases (each = one commit + full gates)

1. **PHASE 1 — backend**: config.toml + config push + live probe of the 4
   endpoints (status codes only, no PII). Commit: config.toml only.
2. **PHASE 2 — package**: `passkeys` dep (owner-granted, newest resolvable)
   in adawy_auth only, seam + repository methods + error codes + l10n
   parity + fake-backed tests. Ledger grows by the new auth tests ONLY via
   the dedicated test session (implementation sessions write zero tests —
   the executor STOPs if frozen tests conflict).
3. **PHASE 3 — shop wiring**: login button + settings entry + shop
   injection of the real authenticator.
4. **PHASE 4 — domain + E2E**: owner uploads `.well-known/assetlinks.json`
   to aladawyshop.com (PM provides exact content from the signing cert
   SHA-256); real-device E2E: register → sign-out → passkey sign-in →
   session lands → sync works (RLS-real token).

## Known risks (disclosed, accepted)

- Supabase passkeys are EXPERIMENTAL — API may change without notice; the
  thin wrapper is the isolation layer. Endpoints re-probed at apply time.
- RP ID change later = every passkey dead (decision 4 exists to prevent this).
- Device-less unit tests cannot run a real ceremony — E2E on a real device
  is the only true proof (APK must carry `--dart-define-from-file=.env`).
- `passkeys` plugin = NEW dependency — explicit owner grant recorded here
  (2026-10-07, in-chat "موافق" on the design that named it).

## Out of scope (this increment)

- iOS passkeys (entitlements + AASA) — follows once Android E2E is proven.
- Passkey management UI (list/rename/delete) — the user endpoints exist;
  a later increment. Admin revoke via secret-key endpoints = never client.
- pack/print/group adoption — one-line wiring each, later campaign.
