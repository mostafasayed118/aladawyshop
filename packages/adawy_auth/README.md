# adawy_auth

Shared authentication for Adawy apps  a fixed-order **4-layer gate** forked
from the frozen demo (`../adawy_super_app`), now the monorepo source of truth.

## Purpose

- One reusable auth stack for every app in `apps/` (group_app, shop_app, …).
- Stable, locale-agnostic error codes (`AuthErrorCode`)  pages map code →
  localized string via `adawy_l10n` (`str.authError(code)`); raw backend
  messages are diagnostic-only and never rendered.
- Demo credentials are injected per-app via `AuthConfig`  nothing hardcoded
  in the repository or pages.
- Inter-layer navigation is app-owned (page callbacks), so each app wires the
  gate into its own router.

## The 4-layer gate

Layer order is FIXED  each step only advances from its own predecessor
state, and wrong input never advances:

```text
┌─────────────────┐   ok    ┌─────────────────┐   ok
│  1. password    │ ──────► │  2. OTP (6-pin) │ ──────► pattern enrolled?
│     (login)     │         │   (otp_page)    │             │
└─────────────────┘         └─────────────────┘      ┌──────┴──────┐
        │ fail                                       ▼             ▼
        ▼                                    ┌────────────┐ ┌────────────┐
   AuthStatus.error                          │ 3a. setup  │ │ 3b. unlock │
   (code + diagnostic                        │  pattern   │ │  pattern   │
    message only)                            └─────┬──────┘ └─────┬──────┘
                                                   └──────┬──────┘
                                                          ▼
                                                 ┌─────────────────┐
                                                 │ 4. biometric /  │
                                                 │    skip         │
                                                 └────────┬────────┘
                                                          ▼
                                                   AuthStatus
                                                   .authenticated
```

Every layer's secrets/state live in `flutter_secure_storage` (platform
keystore/keychain) through `SecureStorageService` (adawy_core). The pattern
is stored as a non-reversible hash  never the raw pattern.

## Public API surface (barrel: `lib/adawy_auth.dart`)

| Export | Role |
| --- | --- |
| `AuthConfig` | Per-app demo credentials + biometric prompt reason (injected, never hardcoded). |
| `AuthErrorCode` | Stable error-code enum: `invalidCredentials`, `signupUnavailable`, `signupFailed`, `networkFallback`, `otpWrong`, `patternTooShort`, `patternWrong`, `biometricFailed`, `biometricUnsupported`. |
| `authError(AuthErrorCode?)` extension | The sole code → localized-string mapper (`auth_error_l10n.dart`); pages render only this, never `AuthFailure.message`. |
| `AuthFailure` / `AuthRepository` | dartz `Either`-based repo: login, verifyOtp, signUp, biometrics; failures carry a stable `code` + diagnostic `message`. |
| `AuthState` / `AuthCubit` | State machine driving the gate. `copyWith` uses the house sentinel idiom: omitted `message`/`code` **preserve**, explicit `null` **clears** (success transitions clear explicitly). |
| `LoginPage`, `OtpPage`, `PatternSetupPage`, `PatternUnlockPage`, `BiometricPage` | The four layer screens; navigation via callbacks (`onOtpRequired`, `onBiometricRequired`, `onAuthenticated`, …). |
| `PatternLock` | Reusable 3×3 dot pattern widget. |

State machine statuses: `initial → loading → otpRequired → patternSetup |
patternRequired → biometricRequired → authenticated`, plus `error`
(pages show a SnackBar keyed on `status == error`, falling back to
`networkFallback` for defensive code-less emits).

## Gates

- `flutter analyze --no-pub packages/adawy_auth` → **0 issues**.
- `flutter test packages/adawy_auth` → **92 tests green** (frozen ledger, `docs/TESTING.md:38-48`, 2026-11-03 re-baseline), across:
  - `test/auth_cubit_test.dart`  10 (layer order, wrong-input isolation,
    pattern-hash non-reversibility, AuthConfig injection).
  - `test/auth_error_codes_test.dart`  14 (every `AuthErrorCode`, no
    credential/raw-exception leakage, no hardcoded strings).
  - `test/auth_state_copy_with_test.dart`  12 (copyWith sentinel contract:
    preserve vs explicit clear; one test per call-site intent  AUTH-HARDEN A1).
