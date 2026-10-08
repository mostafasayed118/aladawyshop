# PASSKEY-AUTH Implementation Plan

> **For agentic workers:** executed via the adawy campaign flow — the PM
> dispatches delegated executor sessions (English prompts built FROM this
> plan), re-verifies every commit independently, and owns live windows and
> pushes. House rules OVERRIDE the generic TDD loop: implementation
> sessions write ZERO new tests (Task 5 is the dedicated test session);
> frozen suites must land at EXACT baseline counts.

**Goal:** shop_app users can register a passkey (signed-in) and sign in
with it directly — full session, local gate skipped (ratified).

**Architecture:** thin REST two-step passkey API on the existing
`SupabaseAuthClient` (Dio, no supabase_flutter) + a `PasskeyAuthenticator`
DI seam in `adawy_auth` wrapping the `passkeys` plugin (owner-granted dep)
+ UI wiring in shop (login button, account-page entry).

**Tech Stack:** Flutter 3.47.5 / Dart 3.13.4, melos 8.9.0 workspace,
Supabase GoTrue experimental passkeys (RP ID `aladawyshop.com`),
`passkeys` package (Corbado, Android+iOS), house secure-storage session.

**Spec:** `docs/superpowers/specs/2026-10-07-passkey-auth-design.md`
(the spec travels with this plan — executors read both).

## Global Constraints

- ZERO new tests in implementation sessions; frozen ledger
  l10n 4 / auth 41 / core 133 / ui 88 / print 92 / pack 187 / group 216 /
  shop 324 = **1085** must land EXACT after every commit (any frozen-test
  conflict = STOP and report).
- NO hardcoded user-visible strings — every string via `context.str` /
  AppStrings AR+EN. The l10n parity test is append-only; adding keys WITH
  the pin bump is EXPLICITLY GRANTED by the owner (2026-10-07 design
  approval) — mechanism-only, disclosed per pin, zero deletions.
- The ONLY new dependency allowed: `passkeys` (Corbado) — newest resolvable,
  added to `packages/adawy_auth/pubspec.yaml` ONLY. Never touch another
  pubspec. Never re-add workmanager.
- NO hardcoded Colors.* — colorScheme only. Files ≤500 lines. Cubit states
  in `<name>_state.dart` re-exported (§4.9). No `git add -A`/stash/reset;
  explicit pathspec commits; NO push (PM-gated).
- Secrets never logged/printed; the anon key is the ONLY key client-side.
- PostgREST/GoTrue error bodies are UNTRUSTED — stable diagnostic tokens
  only, never rendered.
- Live DB/config changes and pushes are PM-only.

---

### Task 1: Backend enablement (PM window — not an executor task)

**Files:**
- Modify: `supabase/config.toml` (auth section)

**Steps:**
- [ ] Add the `[auth.passkey]` + `[auth.webauthn]` blocks exactly as the
      spec §Backend shows. The `rp_origins` value needs the shop signing
      cert SHA-256 (base64url, no padding): `keytool -list -v -keystore
      <shop keystore> -alias <alias>` (or the debug `.android/debug.keystore`,
      password `android`, for the E2E build) — record the exact hash string.
- [ ] `supabase config push --linked` (config.toml is the house gateway
      source of truth; no dashboard clicks).
- [ ] Behavioral probe (status codes only): `POST
      https://<ref>.supabase.co/auth/v1/passkeys/authentication/options`
      with only the `apikey` header → expect 200 + `challenge_id` in the
      body. A `passkey_disabled` error = config did not land — diagnose at
      source before proceeding.
- [ ] Probe registration/options WITHOUT a JWT → expect 401 (proves the
      authed-only posture).
- [ ] Record the observed endpoint paths in the plan + remediation ledger
      (the four exact URLs are the contract Task 2 builds against).
- [ ] Commit: `feat(auth): enable webauthn passkeys (rp aladawyshop.com)`
      — config.toml only, explicit pathspec.

### Task 2: Package layer — core client + adawy_auth seam/repository (executor)

**Files:**
- Modify: `packages/adawy_core/lib/src/net/supabase_auth_client.dart`
- Modify: `packages/adawy_core/lib/src/auth/admin_auth.dart` only if it
  shares a header helper (grep first — do not refactor)
- Create: `packages/adawy_auth/lib/src/passkey/passkey_authenticator.dart`
- Create: `packages/adawy_auth/lib/src/passkey/plugin_passkey_authenticator.dart`
- Modify: `packages/adawy_auth/lib/src/auth_repository.dart`
- Modify: `packages/adawy_auth/lib/src/auth_error_l10n.dart` (switch cases)
- Modify: `packages/adawy_auth/lib/adawy_auth.dart` (barrel exports)
- Modify: `packages/adawy_auth/pubspec.yaml` (the ONE granted dep)
- Modify: `packages/adawy_l10n/lib/...` (AppStrings source files, AR+EN)

**Interfaces (produced — Tasks 3/5 depend on these exact names):**
```dart
// supabase_auth_client.dart
class SupabasePasskeyOptions {
  final String challengeId;
  final Map<String, Object?> options; // PublicKeyCredentialCreation/RequestOptions, base64url fields
  const SupabasePasskeyOptions({required this.challengeId, required this.options});
}
Future<SupabasePasskeyOptions> passkeyRegistrationOptions({required String accessToken}); // POST /auth/v1/passkeys/registration/options, Bearer
Future<void> passkeyVerifyRegistration({required String accessToken, required String challengeId, required Map<String, Object?> credential}); // POST .../registration/verify
Future<SupabasePasskeyOptions> passkeyAuthenticationOptions(); // POST .../authentication/options, apikey only
Future<SupabaseSession> passkeyVerifyAuthentication({required String challengeId, required Map<String, Object?> credential}); // POST .../authentication/verify -> _sessionFrom
// DioException -> SupabaseAuthException via _messageFor, passkey-shaped
// bodies map to 'auth.gotrue_passkey_<code>' stable tokens (no server text).

// passkey_authenticator.dart (the seam — tests fake THIS)
class PasskeyCeremonyCancelled implements Exception {}
class PasskeyUnavailable implements Exception {}
class PasskeyCeremonyFailure implements Exception {}
class PasskeyRegistrationResult { final Map<String, Object?> credential; } // GoTrue verify shape
class PasskeyAssertionResult { final Map<String, Object?> credential; }
abstract class PasskeyAuthenticator {
  Future<bool> isSupported();
  Future<PasskeyRegistrationResult> register(SupabasePasskeyOptions options);
  Future<PasskeyAssertionResult> authenticate(SupabasePasskeyOptions options);
}

// auth_repository.dart
Future<Either<AuthFailure, SupabaseSession>> signInWithPasskey(); // full session, gate skipped, setOtpVerified(true)
Future<Either<AuthFailure, void>> registerPasskey({String? friendlyName}); // requires a persisted real session (store.token())
// + AuthErrorCode.passkeyUnsupported / .passkeyCancelled / .passkeyFailed
// AuthRepository ctor gains `PasskeyAuthenticator? passkeys` (optional,
// positional-last or named — keeps every existing call site compiling).
```

**Steps:**
- [ ] Read the pinned `passkeys` package source in the pub cache AFTER
      `flutter pub get` and map `SupabasePasskeyOptions.options` (base64url
      WebAuthn shapes) to the plugin's register/authenticate request types,
      and the plugin's response types to the GoTrue verify `credential`
      shape: `{ id, rawId, response: { clientDataJSON, attestationObject |
      authenticatorData + signature + userHandle }, type: 'public-key' }`
      with base64url encodings. The spec's §Client + Task 1's recorded
      endpoints are the contract; the plugin source is the mapping truth.
- [ ] `SupabaseAuthClient`: add the 4 methods + the options DTO. Reuse
      `_headers`, `_postToken`-style error mapping, `_sessionFrom` for the
      verify response. Constructor guard unchanged.
- [ ] Seam + real plugin impl: `PluginPasskeyAuthenticator` wraps the
      plugin; plugin exceptions map to the seam's 3 exception types
      (cancel → `PasskeyCeremonyCancelled`, unsupported/NotSupported →
      `PasskeyUnavailable`, everything else → `PasskeyCeremonyFailure`).
- [ ] `AuthRepository`: both methods exactly as the interfaces block.
      `signInWithPasskey` persists via `saveSupabaseSession` +
      `setOtpVerified(true)` — NO pending-gate semantics (ratified bypass).
      `registerPasskey` reads `store.token()`; null/empty →
      `passkeyFailed` (not signed in with a real session).
- [ ] `AuthErrorCode` 3 new values + `authError` switch cases + l10n
      getters (AR+EN): `authPasskeySignIn` (login button),
      `authPasskeyUnsupported`, `authPasskeyCancelled`, `authPasskeyFailed`,
      `accountAddPasskey`, `accountPasskeyAdded`. Parity pin bump
      (granted, append-only, disclosed).
- [ ] Gates: `melos run analyze` (zero issues) + `melos run test` (EXACT
      1085 — the new package has zero new tests; frozen fakes unaffected
      because `PasskeyAuthenticator` is optional-injected) +
      `melos run check:sql` untouched-not-required.
- [ ] Commit: `feat(auth): passkey two-step client + seam + repository`
      — every file above, explicit pathspec.
- DISCLOSURE (2026-10-08, review repair): `registerPasskey()` landed WITHOUT `friendlyName` (brief-verbatim win over the sketch above — naming goes through the PATCH rename flow).

### Task 3: shop wiring (executor)

**Files:**
- Modify: `packages/adawy_auth/lib/src/cubit/auth_cubit.dart` +
  `auth_state.dart` (state fields live in the state file per §4.9)
- Modify: `packages/adawy_auth/lib/src/pages/login_page.dart` (button)
- Modify: `apps/shop_app/lib/features/account/presentation/pages/account_page.dart` (register entry)
- Modify: `apps/shop_app/lib/injection.dart` (real authenticator + support flag)

**Interfaces:**
- Consumes: Task 2's `PasskeyAuthenticator`, `signInWithPasskey`,
  `registerPasskey`, the 6 l10n getters.
- Produces: `AuthCubit.signInWithPasskey()` (emits loading →
  authenticated/authFailure), `AuthCubit.registerPasskey()`,
  `AuthState.passkeyInFlight` (bool, in the state file).

**Steps:**
- [ ] injection.dart: register `PasskeyAuthenticator` →
      `PluginPasskeyAuthenticator()`; pass into `AuthRepository`.
- [ ] login_page: a passkey FilledButton.ton/OutlinedButton under the
      password CTA, shown only when the cubit reports `isSupported` (checked
      once in initState via the repository seam — a fake returns false in
      tests, so frozen login tests see NO new button). onTap →
      `cubit.signInWithPasskey()`; failure states localize via the new
      `authError` codes. Hard rule check: AdawyAppBar/back conventions
      untouched (login is a root page).
- [ ] account_page: one ListTile "إضافة Passkey" →
      `registerPasskey()` → success/failure snackbar (localized; copy is
      fire-and-forget pattern not needed here — plain await + snackbar).
- [ ] Gates: analyze (zero) + test (EXACT ledger — the support gate keeps
      the button out of every frozen harness).
- [ ] Commit: `feat(shop): passkey sign-in button + register entry`

### Task 4: Dedicated TEST session (executor, test-writing grant)

**Files:**
- Create: `packages/adawy_auth/test/passkey_authenticator_test.dart` (fake
  seam behavior + repository mapping: cancelled → passkeyCancelled, etc.)
- Create: `packages/adawy_core/test/passkey_client_test.dart` (http_mock_adapter:
  4 endpoints, options parse, verify → session, error mapping)
- Modify: shop login/account tests ONLY if new UI needs a harness tweak
  (support-false fake keeps old asserts intact)
- l10n parity test: pin bump already landed in Task 2 — verify only.

**Steps:**
- [ ] Write the new tests against the Task 2/3 seams (fakes only — zero
      platform channels; file-length cap respected).
- [ ] Establish the NEW baseline ledger and record it in the remediation
      plan (the old 1085 is superseded).
- [ ] Gates: analyze zero + new ledger exact.
- [ ] Commit: `test(auth): passkey seam/client/repository coverage`

### Task 5: Domain attestation + device E2E (PM + owner)

**Steps:**
- [ ] PM: build the E2E APK **with** `--dart-define-from-file=.env`
      (binding lesson — BUILD SUCCESSFUL is not validation).
- [ ] PM: generate `.well-known/assetlinks.json` content from the signing
      cert SHA-256 used by the E2E APK (debug cert for the device test —
      the file must later carry the PLAY/release cert too, comma-separated
      SHA list).
- [ ] Owner: host the file at `https://aladawyshop.com/.well-known/assetlinks.json`
      (HTTPS, content-type application/json).
- [ ] Device E2E (the only true proof): install → password sign-in →
      account → add passkey (biometric ceremony) → sign-out → login page →
      passkey button → ceremony → **app opens signed-in** → a sync action
      returns real RLS rows (proves the token is real, not demo).
- [ ] Cleanup: probe rows none (no DB writes in this feature); record E2E
      evidence + ledger in the remediation plan.
- [ ] PM push window on owner go.

## Self-review

- Spec coverage: decisions 1-4 → Tasks 2/3 (method+bypass+shop), RP ID →
  Task 1, domain files → Task 5, risks carried in Global Constraints. ✅
- Placeholders: the plugin-type mapping step points at the pinned package
  source (installed truth), not a guess — deliberate, precise. ✅
- Type consistency: `SupabasePasskeyOptions`/`PasskeyAuthenticator` names
  match across Tasks 2/3/4. ✅
