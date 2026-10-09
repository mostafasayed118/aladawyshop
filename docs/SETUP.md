# SETUP — Toolchain, Bootstrap, Env, Dart-Defines, First Build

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
| `SHOP_DEMO_EMAIL` | String | empty | `apps/shop_app/lib/injection.dart:68` | Demo-gate autofill only; stock build autofills nothing |
| `SHOP_DEMO_PASSWORD` | String | empty | `apps/shop_app/lib/injection.dart:69` | Demo-gate autofill only |
| `SHOP_DEMO_OTP` | String | empty | `apps/shop_app/lib/injection.dart:70` | Demo-gate autofill only |
| `SHOP_IDENTITY` | bool | `false` | `apps/shop_app/lib/app.dart:23-26` | `true` swaps theme/shell/pages to website identity; `false` is byte-identical stock |
| `PACK_USE_REMOTE_API` | bool | `false` | `apps/pack_app/lib/injection.dart:32` | `true` uses `RemotePackRepository`; default is mock |
| `PACK_USE_CONTACT_MOCK` | bool | `false` | `apps/pack_app/lib/injection.dart:54` | `true` opts back into mock contact; default is live `pack-contact` |
| `TEST_USER_PASSWORD` | String | none (test-only) | `apps/shop_app/test/push_live_test.dart:81`, `apps/shop_app/test/push_batch_live_test.dart:90` | Live-push test credential; pass on the command line, never commit |
| `DEVICE_PREVIEW` | bool | off | `apps/shop_app/lib/main.dart` (`adawyPreview` gate) | `true` wraps app in DevicePreview frames; release-safe pass-through |

Core fallback `SupabaseConfig.fromEnvironment` (`packages/adawy_core/lib/src/net/supabase_config.dart:29-31`) carries committed defaults; `shop_app` deliberately does NOT use it (`ShopSupabaseConfig.resolve()` fails closed with no defaults).

## 6. First-build checklist per app

1. `shop_app` (supplies): `flutter run --dart-define-from-file=.env` (debug) or build with explicit `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`. Identity preview only with `--dart-define=SHOP_IDENTITY=true`.
2. `pack_app` (pack): default build ships the mock quote repo. Live backend requires `--dart-define=PACK_USE_REMOTE_API=true` plus `SUPABASE_URL` / `SUPABASE_ANON_KEY`; shipping without the flag ships mock (prior release incident).
3. `print_app` (print): mock-only phase; no remote flags wired yet. `group_app` (group): standard defines only.
4. Release APK verification: `flutter build apk --release` (universal) and `flutter build apk --release --split-per-abi` (per-ABI deliverable). Copy the Kotlin-cache fix into any new `android/gradle.properties` (`kotlin.incremental=false`, `org.gradle.caching=false`, `org.gradle.daemon=false`).
5. Confirm zero issues before reporting done: `flutter analyze --no-pub` must print `No issues found!`.

## Source index

| Fact | Source |
|---|---|
| SDK stone 3.47.5 / Dart 3.13.4 | `AGENTS.md:9-12`, `flutter --version` output, `.github/workflows/ci.yml:32-37` |
| No FVM, sdk caret | `AGENTS.md:13-17`, `pubspec.yaml:5-6` |
| Melos 8.9.0 exact | `pubspec.yaml:17`, `AGENTS.md:297`, `.github/workflows/ci.yml:41` |
| Commands bootstrap/analyze/test/codegen/check:sql | `AGENTS.md:296-304`, `pubspec.yaml:20-36`, `.github/workflows/ci.yml:43-53` |
| .env template + gitignore | `apps/shop_app/.env.example`, `.gitignore` |
| Fail-closed resolve | `apps/shop_app/lib/shared/config/shop_supabase_config.dart:18-38` |
| All dart-defines | `apps/shop_app/lib/injection.dart:68-70`, `apps/shop_app/lib/app.dart:23-26`, `apps/pack_app/lib/injection.dart:32,54`, `apps/shop_app/test/push_live_test.dart:81` |
| Core fromEnvironment seam | `packages/adawy_core/lib/src/net/supabase_config.dart:29-31` |
| Android Kotlin-cache fix | `AGENTS.md:318-321` |
| Codegen committed | `AGENTS.md:306-309`, `pubspec.yaml:31-33` |

## Do NOT

- Do NOT commit `.env`, `.env.*` values, `google-services.json`, or `TEST_USER_PASSWORD`.
- Do NOT ship `service_role` client-side; RLS is the boundary, never the key.
- Do NOT run `fvm use`, `git add -A`, or push without an explicit PM go-ahead.
- Do NOT ship `pack_app` release without `--dart-define=PACK_USE_REMOTE_API=true` when the live quote path is required.
