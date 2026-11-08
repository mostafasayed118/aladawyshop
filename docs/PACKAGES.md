# PACKAGES  One Section Per Package (Responsibility, Exports, Multi-App Evidence, Deps, Tests)

Purpose: State each shared package's responsibility, public surface, multi-app evidence, pinned deps, and test count.

Audience: A senior Flutter engineer onboarding in week 1, and the PM auditing compliance.

## 1. adawy_core (shared core: net, storage, DB, sync, money)

1. Responsibility: Dio networking (`DioFactory` + interceptors), `SecureStorageService`, `CompanyConfig` tenant identity, Drift + sync outbox (`OutboxService`, `SyncEngine`, `PullEngine`, transports), `dartz` Either errors, money/format helpers (`formatEgp`, `AppCurrency`, `quote_totals`), `SupabaseConfig`/`SupabaseAuthClient`, prefs/device/log primitives.
2. Public barrel: `packages/adawy_core/lib/adawy_core.dart` (bootstrap, net, quote-submission, prefs, device, error, logging, format, pricing, security, sync, auth, notifications exports).
3. Serves >= 2 apps (governance): `shop_app` sync/outbox + auth client, `pack_app` admin auth + quote/contact remote repos, `group_app` chat/socket + sync, `print_app` config + DioFactory pattern.
4. Pinned-dep notes: `dio ^5.11.1` (apps pin exact `5.11.1`), `drift ^2.35.0` (+ `drift_dev ^2.35.0`, `build_runner ^2.16.1`), `dartz 0.10.1` (stays; no `fpdart`), `uuid ^4.6.0`, `pointycastle ^4.0.0` (pattern-lock PBKDF2 fallback).
5. Test count: 202 (frozen ledger, `docs/TESTING.md:38-48`, 2026-11-03 re-baseline; single-package run). Run:
   ```powershell
   melos run test
   ```

## 2. adawy_ui (shared UI kit: theme, shell, responsive, widgets)

1. Responsibility: `AppTheme` (light/dark, colorScheme-driven), tokens, `GlassCard` (solid light / blur-glass dark only), `AdawyAppBar` (auto-back), `SectionHeader`, `AdawyAppShell` (hosts `MaterialApp.router` delegates), responsive helpers (`AppBreakpoints`, `ResponsiveLayoutBuilder`, `ResponsiveTwoPane`, `adawyGridDelegate`, `AdawyContentWidth`), push transitions, haptics, skeletons, product image, coach marks, coupon/count-up/empty/error/laminate/logo/not-found/option/pill/scaffold/spec/success widgets.
2. Public barrel: `packages/adawy_ui/lib/adawy_ui.dart` (haptics, loading, media, preview, responsive x4, routing, theme x3, widgets).
3. Serves >= 2 apps: `shop_app` theme/shell/grids, `pack_app` shell/tabs/admin table/cards, `group_app` shared chrome, `print_app` shared chrome.
4. Pinned-dep notes: `go_router 18.0.2` exact, `google_fonts 9.0.0` exact, `flutter_animate 4.5.2`, `device_preview 3.0.0` (regular dependency for the `adawyPreview` dart-define gate), `skeletonizer ^3.0.0`, `shared_preferences ^2.5.0`, `adawy_l10n ^0.1.0`.
5. Test count: 128 (frozen ledger, `docs/TESTING.md:38-48`, 2026-11-03 re-baseline). Run `melos run test` from `E:\adawy_work\adawy_monorepo`.

## 3. adawy_auth (4-layer gate + passkeys)

1. Responsibility: 4-layer gate in fixed order (password, OTP, pattern, biometric); `AuthConfig` define-injected demo credentials; `AuthRepository` + `AuthCubit`; inter-layer navigation via app-owned callbacks; `PasskeyAuthenticator` seam (`PluginPasskeyAuthenticator` in prod, fakes in tests); auth error localization tokens.
2. Public barrel: `packages/adawy_auth/lib/adawy_auth.dart` (config, error-l10n, repository, cubit, login/OTP/pattern/biometric pages, passkey authenticators).
3. Serves >= 2 apps: `shop_app` full gate + passkey sign-in/register, `group_app` gate reuse; `pack_app` admin auth rides the shared `SupabaseAuthClient`/`SecureStorageService` pattern from core (gate screens land per app).
4. Pinned-dep notes: `local_auth 3.0.2`, `pinput 6.0.2` exact (7.0.0 reverted: `material_ui` fork breaks `debugCheckHasMaterial`), `passkeys ^2.23.1` (owner-granted WebAuthn), `equatable ^3.0.0`, `flutter_bloc ^9.1.1`, `flutter_animate 4.5.2`, `dartz 0.10.1`; test-only `go_router 18.0.2` exact for the mandated navigation test.
5. Test count: 92 (frozen ledger, `docs/TESTING.md:38-48`, 2026-11-03 re-baseline). Server authenticates the password grant only; layers 2-4 are device-privacy/screen-lock layers (genuine 2FA needs Supabase MFA TOTP follow-up).

## 4. adawy_l10n (localization: AppStrings + context.str)
1. Responsibility: `AppStrings` (AR/EN source) + `l10n_x.dart` (`context.str` accessor). Every user-visible string in every app resolves through this package; no hardcoded Arabic/English.
2. Public barrel: `packages/adawy_l10n/lib/adawy_l10n.dart` (`app_strings.dart`, `l10n_x.dart`).
3. Serves >= 2 apps: all four apps (`shop_app`, `pack_app`, `group_app`, `print_app`) plus `adawy_ui`/`adawy_auth` strings resolve through it (pack admin strings deleted with the PIN era; notification/chat strings added per wave).
4. Pinned-dep notes: Flutter SDK only; zero third-party dependencies (by design, keeps the string surface dependency-free).
5. Test count: 4 (frozen ledger). New strings land in `AppStrings` with both languages in the same commit as their UI.

## 5. adawy_notifications (shared live-read admin notifications surface)

1. Responsibility: the dedup of the pack (`NOTIF 2B-2`) and print (`NOTIF 2B-3`) notification centers, which shipped as byte-level clones: `AdminNotificationsCubit` (`load` / `refresh` / pessimistic `markRead`; an unauthorized throw lands the `signedOut` posture, never `failure`), `AdminNotificationsState` (`rows` of `AdawyNotification`, DERIVED `unreadCount`), `AdminNotificationsSource` (the two-call transport contract the apps' repositories implement), `AdminNotificationsPage` (day-grouped center over the shared `AdawyNotificationsList`; app copy + producer token injected) and `AdminNotificationsBell`.
2. Public barrel: `packages/adawy_notifications/lib/adawy_notifications.dart` (bell, cubit, page, state).
3. Serves >= 2 apps: `pack_app` and `print_app` (each keeps a ~15-line adapter: repository `implements AdminNotificationsSource`, cubit subclass pins its own 401 type, page/bell inject the app's `context.str` copy + `*_quote_submitted` token). Shop/group keep their own Drift-cached realtime centers — a different architecture, not a copy.
4. Pinned-dep notes: `flutter_bloc ^9.1.1` + `equatable ^3.0.0` (this package owns the bloc dependency because `adawy_core` and `adawy_ui` are bloc-free by contract), `adawy_core`/`adawy_l10n`/`adawy_ui` `^0.1.0`. No `go_router` (the bell takes an `onTap` callback).
5. Test count: 10 (frozen ledger). The suite pins the cubit lifecycle, the unauthorized classification, cache-keeps-rows on a generic failure, the pessimistic mark-read receipt, the derived unread count, and the page's mark-all toast (fires on a landed receipt, silent on a failed one, action hidden when everything is read). No strings live here, so `adawy_l10n` parity is untouched.

## Source index

| Fact | Source |
|---|---|
| Core responsibility + barrel | `packages/adawy_core/pubspec.yaml:2,10-26`, `packages/adawy_core/lib/adawy_core.dart` |
| UI responsibility + barrel | `packages/adawy_ui/pubspec.yaml:2,10-35`, `packages/adawy_ui/lib/adawy_ui.dart` |
| Auth responsibility + barrel | `packages/adawy_auth/pubspec.yaml:2,11-38`, `packages/adawy_auth/lib/adawy_auth.dart` |
| L10n responsibility + barrel | `packages/adawy_l10n/pubspec.yaml:2,10-12`, `packages/adawy_l10n/lib/adawy_l10n.dart` |
| Notifications responsibility + barrel | `packages/adawy_notifications/pubspec.yaml:2,14-22`, `packages/adawy_notifications/lib/adawy_notifications.dart` |
| Multi-app evidence (deps) | `apps/shop_app/pubspec.yaml:17-20`, `apps/pack_app/pubspec.yaml:15-19`, `apps/group_app/pubspec.yaml:15-18`, `apps/print_app/pubspec.yaml:15-19` |
| Exact pins (go_router/pdf/printing/melos) | `AGENTS.md:211-219`, `apps/shop_app/pubspec.yaml:24,31-32`, `pubspec.yaml:17` |
| pinput revert + passkeys grant | `packages/adawy_auth/pubspec.yaml:22-38` |
| device_preview 3.0.0 | `packages/adawy_ui/pubspec.yaml:24-32` |
| Test counts 202/122/92/4/7 | `docs/TESTING.md:38-48` (frozen ledger; 2026-11-06 re-baseline adds `adawy_notifications` 7) |
| Gate order / hard rules | `AGENTS.md:190-206,296-304`, `.github/workflows/ci.yml:43-53` |

## Do NOT

- Do NOT add a package that serves fewer than 2 apps.
- Do NOT mix `fpdart` with `dartz`, re-add `workmanager`, or bump `pinput` past `6.0.2` without an on-device OTP pump.
- Do NOT hardcode user-visible strings, surface colors, or per-app copies of barrel widgets.
- Do NOT invent test counts; they cite the frozen ledger until the next push window re-runs full gates.
