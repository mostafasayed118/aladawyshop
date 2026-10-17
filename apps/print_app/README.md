# print_app

Adawy Print  company app 4 (tenant `company_id='print'`). The shared
interceptor chain is wired in `injection.dart`; the quote submit path has a
LIVE remote implementation selected by `--dart-define=PRINT_USE_REMOTE_API=true`
(Edge Function `print-quote`). The default build ships the mock repository.

## Backend configuration (fail-closed)

Since CORE-HARDEN C1 / APP-CONFIG-MIGRATE M3 there are NO committed backend
defaults: the app boots ONLY with the `SUPABASE_URL` / `SUPABASE_ANON_KEY`
dart-defines present  `SupabaseConfig.resolve()` throws a `StateError` at
composition otherwise (ALL modes, dev and release; proven by
`test/injection_test.dart`).

Copy `.env.example` to `.env` (gitignored  never commit values) and pass it
on EVERY run/build:

```powershell
cd apps\print_app
flutter run --dart-define-from-file=.env
# Release builds take EXPLICIT defines (CI secrets), never the local .env:
flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

## Tests

```powershell
flutter test
```

Stock `flutter test` (zero defines) stays green: tests inject the config via
the `supabaseOverride` seam (shop SHOP-PROD 3cdb007 pattern).
