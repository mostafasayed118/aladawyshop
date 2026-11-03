# SETUP  Toolchain, Bootstrap, Env, Dart-Defines, First Build

Purpose: Take a clean machine to a green `melos run analyze` + per-app first build with zero secrets committed.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. SDK (pinned stone)

1. Install the system SDK and verify the exact stone:
   ```powershell
   flutter --version
   ```
   Expected (verified 2026-10-09): `Flutter 3.47.5, channel stable, Framework revision 6a19cca564, Engine af7e796e16, Dart 3.13.4, DevTools 2.60.0`.
2. Do NOT install FVM; no `.fvmrc` exists on this machine. SDK pinning is deferred to the first real stable upgrade.
3. Every member pubspec declares `environment: sdk: ^3.12.0` (caret accepts 3.13.x). If `flutter analyze` reports a constraint mismatch, fix the constraint in-task; zero issues is the gate.
4. Keep the tool-added `analyzer.exclude` blocks (`build/**`, platform dirs) in each `analysis_options.yaml`; they are upstream-recommended additions.

## 2. Melos install (exact version)

1. Activate the exact workspace tooling version once per machine:
   ```powershell
   dart pub global activate melos 8.9.0
   ```
2. Resolve the workspace from the root `E:\adawy_work\adawy_monorepo`:
   ```powershell
   flutter pub get
   dart pub get
   melos bootstrap
   ```
3. Verify the structural gates:
   ```powershell
   flutter analyze --no-pub
   melos run analyze
   ```

## 3. Bootstrap order

1. Run all setup commands from `E:\adawy_work\adawy_monorepo` (the workspace root).
2. Order: `flutter pub get` (workspace resolution) then `melos bootstrap` (link local packages) then `melos run analyze`.
3. Codegen artifacts (`.g.dart`) are committed; analyze must pass with no extra step. Regenerate only when Drift models change:
   ```powershell
   melos run codegen
   ```

## 4. Env files (.env NEVER committed)

1. Copy the template and fill it locally:
   ```powershell
   Copy-Item apps/shop_app/.env.example apps/shop_app/.env
   ```
2. Required keys (see `apps/shop_app/.env.example`): `SUPABASE_URL`, `SUPABASE_ANON_KEY`. Demo-gate autofill (`SHOP_DEMO_EMAIL`, `SHOP_DEMO_PASSWORD`, `SHOP_DEMO_OTP`) stays empty by default (fail-closed). `ADWY_COMPANY_ID=supplies` records tenant identity.
3. The real `.env` is gitignored (`.gitignore` blocks `.env` / `.env.*` except `.env.example`). Never commit values, never ship `service_role`. Run with:
   ```powershell
   flutter run --dart-define-from-file=.env
   ```
4. `apps/shop_app/android/app/google-services.json` is likewise gitignored; copy per machine from the secrets dir, never commit.

## 5. Dart-define matrix (mined from source)

| Define | Type | Default | Read site | Effect |
|---|---|---|---|---|
| `SUPABASE_URL` | String | empty (fail-closed) | `apps/shop_app/lib/shared/config/shop_supabase_config.dart:21` | Supabase project URL; missing value throws at composition |
| `SUPABASE_ANON_KEY` | String | empty (fail-closed) | `apps/shop_app/lib/shared/config/shop_supabase_config.dart:22` | Publishable key in `apikey` header; only client key allowed |
| `SHOP_DEMO_EMAIL` | String | empty | `apps/shop_app/lib/injection_registrations.dart` (`AuthConfig.demoEmail`) | Demo-gate autofill only; stock build autofills nothing |
| `SHOP_DEMO_PASSWORD` | String | empty | `apps/shop_app/lib/injection_registrations.dart` (`AuthConfig.demoPassword`) | Demo-gate autofill only |
| `SHOP_DEMO_OTP` | String | empty | `apps/shop_app/lib/injection_registrations.dart` (`AuthConfig.demoOtp`) | Demo-gate autofill only; the on-screen hint is debug-only |
| `SHOP_IDENTITY` | bool | `false` | `apps/shop_app/lib/shared/shop_identity.dart` (`shopIdentity`) | `true` swaps theme/shell/pages to website identity; `false` is byte-identical stock |
| `PACK_USE_REMOTE_API` | bool | `false` | `apps/pack_app/lib/injection.dart` (`_useRemoteApi`) | `true` uses `RemotePackRepository`; default is mock |
| `PACK_USE_CONTACT_MOCK` | bool | `false` | `apps/pack_app/lib/injection.dart` (`useContactMock`) | `true` opts back into mock contact; default is live `pack-contact` |
| `PRINT_USE_REMOTE_API` | bool | `false` | `apps/print_app/lib/injection.dart` (`_useRemoteApi`) | `true` uses `RemotePrintQuoteRepository` / live `print-quote`; default is mock |
| `TEST_USER_PASSWORD` | String | none (test-only) | `apps/shop_app/test/push_live_test.dart`, `apps/shop_app/test/push_batch_live_test.dart` | Live-push test credential; pass on the command line, never commit |
| `DEVICE_PREVIEW` | bool | off | `packages/adawy_ui/lib/src/preview/adawy_preview.dart` (`_kDevicePreview`) | `true` wraps app in DevicePreview frames; release-safe pass-through |
| `SENTRY_DSN` | String | empty | `apps/*/lib/main.dart` (`AdawySentry.init`) | Enables Sentry only when non-empty; empty = no init (fail-closed) |
| `SENTRY_RELEASE` | String | empty | `packages/adawy_core/lib/src/observability/sentry_bootstrap.dart` | Sentry release tag |
| `ADAWY_ENV` | String | empty | `packages/adawy_core/lib/src/observability/sentry_bootstrap.dart` | Sentry environment tag |

`SupabaseConfig.fromEnvironment` (`packages/adawy_core/lib/src/net/supabase_config.dart`, `fromEnvironment`) is a raw define passthrough with **NO committed defaults** (empty strings when the defines are absent) and is unvalidated  const-context use only. `SupabaseConfig.resolve()` throws in ALL modes when either define is missing; every app composes through `resolve()` (fail-closed).

## 6. First-build checklist per app

1. `shop_app` (supplies): `flutter run --dart-define-from-file=.env` (debug) or build with explicit `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`. Identity preview only with `--dart-define=SHOP_IDENTITY=true`.
2. `pack_app` (pack): default build ships the mock quote repo. Live backend requires `--dart-define=PACK_USE_REMOTE_API=true` plus `SUPABASE_URL` / `SUPABASE_ANON_KEY`; shipping without the flag ships mock (prior release incident).
3. `print_app` (print): default build ships the mock quote repo. Live backend requires `--dart-define=PRINT_USE_REMOTE_API=true` plus `SUPABASE_URL` / `SUPABASE_ANON_KEY` (Edge Function `print-quote`). `group_app` (group): standard defines only.
4. Release APK verification: `flutter build apk --release` (universal) and `flutter build apk --release --split-per-abi` (per-ABI deliverable). Copy the Kotlin-cache fix into any new `android/gradle.properties` (`kotlin.incremental=false`, `org.gradle.caching=false`, `org.gradle.daemon=false`).
5. Confirm zero issues before reporting done: `flutter analyze --no-pub` must print `No issues found!`.

## 7. Passkey config guard (after ANY `supabase config push`)

Rule: after ANY `supabase config push`, run `powershell -NoProfile -File scripts/probe_passkey_config.ps1`; a `passkey_disabled` answer means re-PATCH the auth config before shipping. CLI 2.109.1 silently ignores `[auth.passkey]` / `[auth.webauthn]` on `config push` (observed `auth=updated` while the live probe still answered `passkey_disabled`), so a push can reset passkeys.

1. Run the probe (reads `SUPABASE_URL` + `SUPABASE_ANON_KEY` from the environment, or `-Url` / `-AnonKey`; posts to `/auth/v1/passkeys/authentication/options` with the `apikey` header only and never prints the key):
   ```powershell
   powershell -NoProfile -File scripts/probe_passkey_config.ps1
   ```
2. Read the exit code: `0` = enabled (HTTP 2xx and no `passkey_disabled`); `1` = disabled, unreachable, or missing input. Output is one status line plus one result line, e.g. `HTTP 400 error=passkey_disabled rpId=none`.
3. On `passkey_disabled`, re-PATCH `/v1/projects/{ref}/config/auth` (enablement + `rp_id=aladawyshop.com` + both `rp_origins`) before shipping.

## Source index

| Fact | Source |
|---|---|
| SDK stone 3.47.5 / Dart 3.13.4 | `AGENTS.md` §1, `flutter --version` output, `.github/workflows/ci.yml` (SDK pin step) |
| No FVM, sdk caret | `AGENTS.md` §1, `pubspec.yaml` (`environment:`) |
| Melos 8.9.0 exact | `pubspec.yaml` (`dev_dependencies`), `AGENTS.md` §4.2, `.github/workflows/ci.yml` (Activate melos step) |
| Commands bootstrap/analyze/test/codegen/check:sql | `AGENTS.md` §5-6, `pubspec.yaml` (`melos.scripts`), `.github/workflows/ci.yml` (steps by name) |
| .env template + gitignore | `apps/shop_app/.env.example`, `.gitignore` |
| Fail-closed resolve | `apps/shop_app/lib/shared/config/shop_supabase_config.dart` (`resolve()`) |
| All dart-defines | §5 matrix above (each row names its read site) |
| Core fromEnvironment seam | `packages/adawy_core/lib/src/net/supabase_config.dart` (`fromEnvironment` / `resolve()`) |
| Android Kotlin-cache fix | `AGENTS.md` §5 |
| Passkey probe guard | `supabase/config.toml:61-69`, `scripts/probe_passkey_config.ps1` |
| Codegen committed | `AGENTS.md` §5, `pubspec.yaml` (`melos.scripts.codegen`) |

## Do NOT

- Do NOT commit `.env`, `.env.*` values, `google-services.json`, or `TEST_USER_PASSWORD`.
- Do NOT ship `service_role` client-side; RLS is the boundary, never the key.
- Do NOT run `fvm use`, `git add -A`, or push without an explicit PM go-ahead.
- Do NOT ship `pack_app` release without `--dart-define=PACK_USE_REMOTE_API=true` when the live quote path is required.
- Do NOT accept a `passkey_disabled` probe after a `config push`; re-PATCH the auth config first (see §7).
