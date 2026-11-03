# Adawy Monorepo

Flutter monorepo (pub workspace + Melos)  one codebase for the Aladawy group apps:

| App | Mirrors | company_id |
|---|---|---|
| `apps/shop_app` | aladawyshop.com (B2C supplies catalog) | `'supplies'` |
| `apps/pack_app` | aladawypack.com (B2B packaging catalog + quote builder) | `'pack'` |
| `apps/print_app` | print business line (quote builder; remote submit via `print-quote`, `PRINT_USE_REMOTE_API=true`) | `'print'` |
| `apps/group_app` | adawygroup.com (corporate portfolio + chat) | `'group'` |

Shared packages: `adawy_core` (Dio, Drift + sync outbox), `adawy_ui` (AppTheme,
GlassCard, AdawyAppBar, SectionHeader), `adawy_auth` (4-layer gate), `adawy_l10n`
(AppStrings  AR/EN via `context.str`).

## Requirements

- Flutter `3.47.5 stable` / Dart `3.13.4` (system install  no FVM yet)
- Melos **8.9.0 exact**  the global activation must match the workspace version:

```powershell
dart pub global activate melos 8.9.0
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
melos run format    # dart format --set-exit-if-changed (CI gate since 2026-11-03)
melos run check:sql # protected-RPC invariants (migrations touching them)
```

Current test ledger: shop 639 / group 225 / pack 190 / core 202 / ui 122 /
auth 92 / print 95 / l10n 4 = 1569 (fresh 2026-11-03: full `melos run test`
exit 0 after the audit-remediation wave; adawy_core −1 = the dead
`DeviceInfoService` test removed with its production surface).

## DEMO-MODE INVARIANT (production/release gate)

Production/release `.env` files must NEVER define `SHOP_DEMO_*` /
`PACK_DEMO_*` defines  demo credentials are debug-only fixtures (empty by
default; the gate fails closed on empty config  AUTH-DEMO-HARDEN). A
release build shipping non-empty demo defines is a process breach.

## Running shop_app

```powershell
cd apps\shop_app
# Requires .env with SUPABASE_URL / SUPABASE_ANON_KEY (fail-closed without it):
flutter run --dart-define-from-file=.env
```

## Offline-first push (shop_app → Supabase)

Quotes are written locally (Drift) first, then the sync outbox pushes them to
the deployed Edge Function `push_outbox_batch` (JWT sub → user_companies
membership + role check, atomic `push_create_quote` RPC, PK-based idempotency —
resending the same outbox key returns 200 + the original row, never a
duplicate).

Live end-to-end check  **OFF by default**; the normal suite
(`melos run test`) never touches the cloud:

```powershell
cd apps\shop_app
flutter test test/push_live_test.dart --dart-define=RUN_LIVE_PUSH=true
```

The live test leaves its quote in the cloud deliberately  it is the evidence
of the first real push.

## Running pack_app

```powershell
# Mock backend (offline demo  quotes live in memory only):
flutter run

# Real backend (Supabase Edge Function `pack-quote`  quotes persist and the
# admin console sees them):
flutter run --dart-define=PACK_USE_REMOTE_API=true
```

## Building the deliverable APK

```powershell
cd apps\pack_app
flutter build apk --release --split-per-abi --dart-define=PACK_USE_REMOTE_API=true --obfuscate --split-debug-info=build/symbols-pack
```

Outputs in `build\app\outputs\flutter-apk\`:
`app-arm64-v8a-release.apk` (~18.6MB  the one most phones need),
`app-armeabi-v7a-release.apk`, `app-x86_64-release.apk`.

> **NOTE:** building WITHOUT the dart-define ships the app with the MOCK quote
> repository  quotes will not reach Supabase and the admin console will not
> show them. The deliverable must carry `--dart-define=PACK_USE_REMOTE_API=true`.

## Admin console (pack_app)

- Entry: **About tab → bottom "لوحة الإدارة"** → pushed full-screen `/admin`.
- **Auth (Task 5.7, LIVE 2026-09-30):** email + password login via Supabase
  Auth; the console reads `pack_quotes` directly through the
  `pack_quotes_admin_select` RLS policy with the admin's own user JWT
  (select own-company rows where `user_companies.role='admin'`).
  Admin account: `pack-admin@adawygroup.com` (password handed to the
  operator out-of-band  never in code). The `pack-admin-quotes` Edge
  Function is RETIRED (deleted, `ADMIN_PIN` secret unset, retired URL → 404).
- **STATUS 2026-09-30:** live-verified  admin JWT sees the row, anon sees
  0, non-admin authed user sees 0 (test row submitted + deleted, table left
  clean). `pack_app` tests: 187 green.

## Known divergences from the frozen demo (`../adawy_super_app`, read-only)

- `packages/adawy_ui` and `packages/adawy_auth` were forked from the demo,
  then diverged (responsive helpers, SectionHeader flex fix, injected
  `AuthConfig`, app-owned navigation). The demo copies are untouched; the
  monorepo barrels are the source of truth.
- Barrel doc comments used to claim "extracted verbatim"  corrected
  2026-09-30 (remediation 4.2); they now say "forked, then diverged".

## Hard rules (full manual: `AGENTS.md`)

1. Every user-visible string via `context.str` (AR/EN)  no hardcoded text.
2. No hardcoded `Colors.*`  `Theme.of(context).colorScheme` only.
3. Tab switches use `go`; secondary screens use `push`.
4. Windows Android builds need the Kotlin-cache lines in each app's
   `android/gradle.properties` (already applied to all four apps).
