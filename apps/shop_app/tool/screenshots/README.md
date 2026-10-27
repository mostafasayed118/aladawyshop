# shop_app — state-screenshot harness

Pilot harness that drives the **real shop_app UI** and captures every screen/state with
the OS (`adb screencap`), not Flutter's screenshot API. State comes from a local mock
backend or from the app's own demo/real session.

First proven run (2026-10-28, Infinix X6882 / Android 14): 12 shots in 4 groups —
onboarding ×3, login, sign-up, forgot-password, OTP layer, pattern setup/lock, passkey,
and the invalid-credentials error. `flutter analyze` clean, `flutter test` 639/639.

## Files

| File | Role |
|---|---|
| `shots.dart` | app-agnostic in-app driver (vendored, MIT — see ATTRIBUTION.md) |
| `shots_main.dart` | shop_app entrypoint: DI + router + providers, minus analytics/FCM/permissions |
| `mock/routes.json` | mock backend routes (empty for the auth-only pilot; add fixtures for data states) |

Output goes to `build/screenshots/android/` (`screens/README.md` + zip), which is gitignored.

## Run

Use the global skill `flutter-state-screenshots` (installed at
`~/.agents/skills/flutter-state-screenshots`), which bundles the mock server, the
packaging scripts and the Windows runner:

```powershell
~\.agents\skills\flutter-state-screenshots\scripts\run_android.ps1 `
  -AppDir E:\adawy_work\adawy_monorepo\apps\shop_app
```

Manual equivalent:

```powershell
python mock_server.py            # MOCK_DIR/OUT_DIR/PLATFORM/DEVICE env vars
adb reverse tcp:8787 tcp:8787
flutter run -d <serial> -t tool/screenshots/shots_main.dart --dart-define-from-file=.env
# wait for "SHOTS: DONE", then:
python package.py build\screenshots\android\raw build\screenshots\android --platform android
```

## One-time local setup (never committed)

1. Copy `apps/shop_app/.env` and `android/app/google-services.json` from the main tree
   into any fresh worktree (both are gitignored).
2. Cleartext to the mock: add `<application android:usesCleartextTraffic="true"/>` to
   `android/app/src/debug/AndroidManifest.xml`.
3. **Signed-out state on a device that already has a session:** debug-only
   `applicationIdSuffix = ".shots"` in `build.gradle.kts` + a matching client in
   `google-services.json`. Installs a separate package (no data/session collision);
   uninstall it afterwards. Do NOT `pm clear` the owner's app.

## Scope and known gaps

- Covered now: first run/onboarding, the full signed-out auth stack, login submit error.
- Not covered: authenticated screens (`/home`, catalog, cart, account, quotes) — they need
  either a real demo session or mock Supabase endpoints (`/auth/v1/token`,
  `/rest/v1/*`) with fixtures. Add them in `mock/routes.json` + `fixtures/`, then add a
  group to `shots_main.dart`.
- Long screens: use `shotLong()` (captures `_scrollN`).
- Screenshots may contain personal data when run against a real session; keep them local.
