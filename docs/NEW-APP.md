# New App Checklist

Purpose: add company app #5 without rediscovering the monorepo wiring.

## 1. Scaffold

1. Copy the closest existing app (`apps/print_app` is the smallest remote-capable
   skeleton; `apps/pack_app` has the admin console).
2. Rename the Dart package (`name:` in `pubspec.yaml`), the imports, and the
   Android application id / iOS bundle id.
3. `workspace: apps/*` already picks the new directory up; run
   `flutter pub get` from the workspace root.
4. Add the mandatory Windows Kotlin-cache lines to
   `android/gradle.properties` (`AGENTS.md` §5):
   `kotlin.incremental=false`, `org.gradle.caching=false`,
   `org.gradle.daemon=false`.

## 2. Identity + config

1. Set the tenant with `CompanyConfig('<company_id>')` in the app's
   `injection.dart`; every repository query must filter `company_id`
   (`docs/multitenancy.md`).
2. Compose Supabase only through `SupabaseConfig.resolve()` (fail-closed).
3. Provide `.env.example` with `SUPABASE_URL` / `SUPABASE_ANON_KEY` and any
   app-specific flags; `.env` stays gitignored.
4. Add the app's defines to `docs/SETUP.md` §5 matrix.

## 3. Structure

1. `lib/main.dart` → `lib/app.dart` → `lib/injection.dart`; router is a
   factory (`build<App>Router()`), never a global.
2. Feature-first: `features/<name>/{data,domain,presentation}`; shared data at
   app level only if several features use it (shop precedent).
3. Reuse `adawy_ui` / `adawy_core` / `adawy_auth` / `adawy_l10n`; a new
   `packages/` member is allowed only when it serves >= 2 apps (`AGENTS.md` §4.1).

## 4. Gates

1. `flutter analyze --no-pub` → `No issues found!`
2. `flutter test` (add the app to the test ledger in `README.md`).
3. File cap: no new `lib/` file > 500 lines unless listed in
   `docs/file-cap-exceptions.md`.
4. Strings: AR/EN getters only; theme colors from `colorScheme`.
5. If the app ships remote calls, add its edge functions to
   `supabase/config.toml` AND the CI `verify_jwt` expected list.
