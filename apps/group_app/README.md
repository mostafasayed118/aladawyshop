# group_app

Adawy Group  company app 3 (tenant `company_id='group'`): group home +
catalog + customer chat (Supabase Auth, G4a).

## Backend configuration (fail-closed)

Since CORE-HARDEN C1 there are NO committed backend defaults: the app boots
ONLY with the `SUPABASE_URL` / `SUPABASE_ANON_KEY` dart-defines present —
`SupabaseConfig.resolve()` throws a `StateError` at composition otherwise
(ALL modes, dev and release).

Copy `.env.example` to `.env` (gitignored  never commit values) and pass it
on EVERY run/build:

```powershell
cd apps\group_app
flutter run --dart-define-from-file=.env
# Release builds take EXPLICIT defines (CI secrets), never the local .env:
flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

## Tests

```powershell
flutter test
```

Stock `flutter test` (zero defines) stays green: tests inject the config via
the `supabaseOverride` seam (shop SHOP-PROD 3cdb007 pattern). LIVE tests are
gated OFF by default and are define-driven  see the header of
`test/live_rls_probe_test.dart` for the RUN_LIVE_RLS invocation (its defines
belong ONLY in live-test docs/commands, never in the release `.env`).
