# pack_app

Aladawy Pack  company app 2 (tenant `company_id='pack'`), a B2B packaging
catalog + quote builder mirroring aladawypack.com (owner-consented mirror).

## Running

Backend configuration is FAIL-CLOSED (CORE-HARDEN C1 / APP-CONFIG-MIGRATE):
no committed defaults  the app composes ONLY when the `SUPABASE_URL` /
`SUPABASE_ANON_KEY` dart-defines are present (`SupabaseConfig.resolve()`
throws a `StateError` otherwise, ALL modes). Copy `.env.example` to `.env`
(gitignored  never commit values) and pass it on EVERY run/build:

```powershell
cd apps\pack_app
flutter run --dart-define-from-file=.env
# Deliverable quote/contact path (production behavior)  remote-first AND
# the real backend; PACK_USE_REMOTE_API must ride every deliverable build.
# Release builds take EXPLICIT defines (CI secrets), never the local .env:
flutter build apk --release --dart-define=PACK_USE_REMOTE_API=true --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

## Deliverables (TASK PACK-POLISH release gate, 2026-10-03)

Built on Flutter 3.47.5 / Dart 3.13.4 with
`--dart-define=PACK_USE_REMOTE_API=true` (a build WITHOUT this flag ships the
mock quote repo  never deliver that):

| Artifact | Size | Notes |
|---|---|---|
| `app-release.apk` (universal) | 60.9 MB | gate only  carries 3 engine copies |
| `app-armeabi-v7a-release.apk` | 19.3 MB | split-per-abi |
| `app-arm64-v8a-release.apk` | 21.6 MB | split-per-abi  **the deliverable** |
| `app-x86_64-release.apk` | 23.0 MB | split-per-abi |

Paths: `build\app\outputs\flutter-apk\`.

## Gates

- `flutter analyze --no-pub`  0 issues
- `flutter test`  176 green (baseline 150 at the deps-refresh; suite grew
  with PACK-GROUP-VERIFY / PACK-EXPORT-WIRING / PACK-POLISH tests)
- `responsive_viewport_test.dart`  approved viewport matrix 375/430/810/
  1080/1440/1680, no overflow
- `phase6_smoke_test.dart`  EN + dark sweeps (never `pumpAndSettle`: the
  partners marquee ticker repeats forever)

## Offline-first imagery

All imagery is bundled under `assets/pack/` (`products/`, `partners/`,
`leadership/`, `factory/`) mirroring the site 1:1; URLs map to assets via
`shared/data/pack_asset_prefixes.dart` through the shared
`AdawyProductImage` (asset-first, network fallback, icon last resort).
Factory photos on the home hero: source
`https://aladawypack.com/wp-content/themes/aladawy-pack/assets/factory/`
(owner-site consent precedent), recompressed to 800px webp q55 (~109KB total).
