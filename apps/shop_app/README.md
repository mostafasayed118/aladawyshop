# shop_app

AlAdawy Shop  company app 1 (tenant `company_id='supplies'`). Flutter member
of the adawy_monorepo workspace (see the root `AGENTS.md` for house rules).

## Configuration  dart-defines, fail-closed

Backend composition is injected at BUILD time. There are NO committed
defaults: a binary built without the defines **throws at boot** (release and
debug alike) instead of silently pointing at a placeholder backend.

| Define | Purpose |
|---|---|
| `SUPABASE_URL` | Live Supabase project base URL |
| `SUPABASE_ANON_KEY` | Publishable anon key (RLS is the boundary, not key secrecy) |
| `SHOP_DEMO_EMAIL` / `SHOP_DEMO_PASSWORD` / `SHOP_DEMO_OTP` | Demo-gate autofill, DEBUG convenience only  empty by default |

Setup: copy `.env.example` to `.env`, fill it in. `.env` is gitignored —
**never commit real values**; secrets live only in the operator's local
`.env` (or CI secrets), passed via `--dart-define-from-file`.

## Development

```powershell
# from apps/shop_app (workspace resolution comes from the root)
flutter run --dart-define-from-file=.env

# scoped gates (asset-failures when run from the repo ROOT are a known
# pre-existing issue  always run these from apps/shop_app)
flutter analyze --no-pub
flutter test
```

Live-sync test suites stay inert unless explicitly enabled:

```powershell
flutter test test/push_live_test.dart --dart-define=RUN_LIVE_PUSH=true `
  --dart-define=TEST_USER_EMAIL=... --dart-define=TEST_USER_PASSWORD=...
```

## Release builds

The defines are mandatory for a binary that can boot  a release built
without them compiles fine but fails closed at startup.

```powershell
# from apps/shop_app  release builds take EXPLICIT defines (CI secrets),
# never the operator's local .env (it carries non-empty stale SHOP_DEMO_*
# values): demo defines must stay EMPTY in any store build.
flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
flutter build appbundle --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

Current version: `1.0.0+1` (`apps/shop_app/pubspec.yaml`).

**Signing (PM decision pending):** `android/app/build.gradle.kts` releases
with the DEBUG signing config (`signingConfigs.getByName("debug")`). No
release keystore exists; one must be provisioned + wired via
`key.properties` before any store upload. Nothing was generated in this task.

## Notes

- Catalog imagery is bundled (`assets/products/`, 53 webp)  offline-first.
- Quote PDFs embed Amiri-Regular (OFL license in `assets/fonts/`).
- shop_app resolves its own backend values via `ShopSupabaseConfig.resolve()`
  (define-parsing lives HERE, not in core).
- DEMO-MODE INVARIANT: release `.env` must NEVER define `SHOP_DEMO_*`
  defines  demo credentials are debug-only fixtures (AUTH-DEMO-HARDEN);
  see the root README.
