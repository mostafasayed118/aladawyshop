# Adawy Monorepo

Flutter monorepo (pub workspace + Melos) — one codebase for the Aladawy group apps:

| App | Mirrors | company_id |
|---|---|---|
| `apps/shop_app` | aladawyshop.com (B2C supplies catalog) | `'supplies'` |
| `apps/pack_app` | aladawypack.com (B2B packaging catalog + quote builder) | `'pack'` |

Shared packages: `adawy_core` (Dio, Drift + sync outbox), `adawy_ui` (AppTheme,
GlassCard, AdawyAppBar, SectionHeader), `adawy_auth` (4-layer gate), `adawy_l10n`
(AppStrings — AR/EN via `context.str`).

## Requirements

- Flutter `3.49.0-1.0.pre-57` / Dart `3.12.2` (system install — no FVM yet)
- Melos **7.8.2 exact** — the global activation must match the workspace version:

```powershell
dart pub global activate melos 7.8.2
```

## Setup

```powershell
cd E:\adawy_work\adawy_monorepo
dart pub get
melos bootstrap
```

## Gates (must pass before any handoff)

```powershell
melos run analyze   # must end: No issues found!
melos run test      # all package + app tests green
```

## Running shop_app

```powershell
cd apps\shop_app
flutter run -d windows          # desktop window (window_manager) + DevicePreview panels in debug
flutter run                     # Android device — desktop-only plugins are platform-guarded
```

## Offline-first push (shop_app → Supabase)

Quotes are written locally (Drift) first, then the sync outbox pushes them to
the deployed Edge Function `push_outbox_batch` (JWT sub → user_companies
membership + role check, atomic `push_create_quote` RPC, PK-based idempotency —
resending the same outbox key returns 200 + the original row, never a
duplicate).

Live end-to-end check — **OFF by default**; the normal suite
(`melos run test`) never touches the cloud:

```powershell
cd apps\shop_app
flutter test test/push_live_test.dart --dart-define=RUN_LIVE_PUSH=true
```

The live test leaves its quote in the cloud deliberately — it is the evidence
of the first real push.

## Running pack_app

```powershell
# Mock backend (offline demo — quotes live in memory only):
flutter run

# Real backend (Supabase Edge Function `pack-quote` — quotes persist and the
# admin console sees them):
flutter run --dart-define=PACK_USE_REMOTE_API=true
```

## Building the deliverable APK

```powershell
cd apps\pack_app
flutter build apk --release --split-per-abi --dart-define=PACK_USE_REMOTE_API=true
```

Outputs in `build\app\outputs\flutter-apk\`:
`app-arm64-v8a-release.apk` (~18.6MB — the one most phones need),
`app-armeabi-v7a-release.apk`, `app-x86_64-release.apk`.

> **NOTE:** building WITHOUT the dart-define ships the app with the MOCK quote
> repository — quotes will not reach Supabase and the admin console will not
> show them. The deliverable must carry `--dart-define=PACK_USE_REMOTE_API=true`.

## Admin console (pack_app, demo)

- Entry: **About tab → bottom "لوحة الإدارة"** → pushed full-screen `/admin`.
- **DEMO PIN: `1971`** — typed per session in the UI; the client carries no secret.
- **Known deviation (demo-accepted 2026-09-29):** the deploy token lacks
  `edge_functions_secrets_write`, so `ADMIN_PIN` could not be set as a Supabase
  project secret; the `pack-admin-quotes` Edge Function ships an
  `ADMIN_PIN ?? '1971'` fallback behind a `TODO(prod)` comment.
  Production path: `supabase secrets set ADMIN_PIN=<random>` + delete the
  fallback + move to Supabase Auth + RLS admin-role policy, in a separate commit.

## Hard rules (full manual: `AGENTS.md`)

1. Every user-visible string via `context.str` (AR/EN) — no hardcoded text.
2. No hardcoded `Colors.*` — `Theme.of(context).colorScheme` only.
3. Tab switches use `go`; secondary screens use `push`.
4. Windows Android builds need the Kotlin-cache lines in each app's
   `android/gradle.properties` (already applied to both apps).
