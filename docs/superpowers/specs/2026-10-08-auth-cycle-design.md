# AUTH-CYCLE — Complete the authentication cycle in shop_app (design spec)

Date: 2026-10-08 | Owner-approved: scope 1+2+3+4 ratified (self-signup = YES)
Status: APPROVED — campaign flow (PM probe → executor → PM gates)
Builds on: PASSKEY-AUTH + ACCOUNT-FULL (landed+pushed at a6df907; ledger 1154)

## The four gaps (all verified at source 2026-10-08)

### G1 — Boot session restore (router.dart:86 `initialLocation: '/login'`, zero redirect)
A returning user with a LIVE stored session lands on /login every launch.
Design:
- `AuthCubit.restore()` — called ONCE at app boot (app-level provider create,
  fire-and-forget): reads storage; ONLY a real session (`isSupabaseSession()`)
  emits `status: authenticated` (demo-gate sessions are per-boot flows, never
  restored — disclosed). `AuthState` gains `restoring` (bool, default TRUE at
  construction; restore flips it false in both endings) so the router can wait.
- Router redirect (the new central gate): `GoRouter` gains
  `refreshListenable` wired to the AuthCubit stream (house-standard
  GoRouterRefreshStream pattern) + a `redirect`:
  - while `restoring` → no redirect (render wherever we are; /login briefly).
  - `authenticated` → any of /login /otp /forgot-password redirects to /home.
  - NOT authenticated (restoring done) → any route OUTSIDE the public set
    {/login, /otp, /forgot-password} redirects to /login.
  - Demo-gate note: the gate flow (login→otp→pattern→bio) runs INSIDE the
    cubit's authenticated transition; the OTP/pattern/biometric pages live on
    /otp + gate-internal routes — verify the actual gate route structure at
    source and classify each route public/private; DISCLOSE the final map.
- app.dart's AuthGate listener keeps its FCM side-effects (initial → stop,
  authenticated → start) — restore's authenticated emit ALSO fires FCM
  start; the boot create's direct start call stays (idempotent service).

### G2 — Token refresh + 401 recovery (auth_interceptor.dart is attach-only)
JWT dies at 1h; every authed call then 401s into silent RLS-empty answers.
Design (reactive single-flight, no timers):
- `AuthInterceptor` gains an `onError` handler: a 401 from a NON-auth
  endpoint (never loop on /auth/v1/* themselves) triggers a SINGLE-FLIGHT
  refresh: one `SupabaseAuthClient.refresh(refreshToken)` (exists), persist
  via saveSupabaseSession, then retry the ORIGINAL request ONCE with the
  new token. Concurrent 401s await the same in-flight refresh (a plain
  Future lock — no QueuedInterceptor, which would serialize all traffic).
- Refresh failure (revoked/expired refresh token) = SESSION DEAD: clear
  storage + invoke an injected `onSessionDead` callback → app wires it to
  AuthCubit (emit initial → the G1 redirect lands /login + FCM stops via
  the existing listener). No silent zombie state.
- Interceptor construction gains the client + callback (named optionals —
  every existing composition compiles; tests inject fakes).
- TOKEN-IN-HAND discipline (binding lesson): the retried request carries
  the fresh token explicitly — never re-read across the refresh await.

### G3 — Forgot password (zero recovery today)
Email-OTP flow — fully in-app, NO deep links (the email-link flow needs
hosted redirects; rejected for mobile-first):
- POST /auth/v1/otp {email, create_user: false} → 6-digit code emailed.
- POST /auth/v1/verify {type: 'email', email, token} → SESSION.
- Then PUT /auth/v1/user {password: new} (the account client — landed).
- UI: login page "نسيت كلمة المرور؟" → forgot_password_page (email step →
  code step → new-password step, one page, 3 steps) → lands signed-in at
  /home. Wrong code = localized error; resend throttled client-side (60s).
- Error contract probed live (Task A) before building.

### G4 — Self sign-up (owner decision: customers self-register)
- `AuthRepository.signUp` EXISTS (email+password+display_name;
  auto-confirm project → session immediately).
- UI: login page "إنشاء حساب" → sign_up_page (name + email + password +
  confirm; validation: email shape, >=6 password, match) → signUp →
  session lands → authenticated → redirect /home (G1's redirect covers it).
- needsEmailConfirmation == true (if the project flips off auto-confirm):
  a "check your inbox" state (localized) — no deep-link verification, the
  user then logs in normally. Disclosed as the documented posture.

## Layers (house patterns — unchanged)
- **adawy_core**: interceptor upgrade (refresh single-flight + onSessionDead
  + auth-path exclusion list); NO new endpoints needed (otp/verify are
  plain GoTrue posts — add `sendEmailOtp(email)` + `verifyEmailOtp(email,
  code)` to SupabaseAuthClient, error tokens `auth.gotrue_otp_*`).
- **adawy_auth**: AuthCubit.restore() + `restoring` state + signOut stays;
  repository: `requestPasswordReset(email)` (otp send), `verifyResetCode
  (email, code)` (verify → session persist DIRECTLY — a verified reset code
  IS the server auth; same ratified bypass class as passkey),
  `completePasswordReset(newPassword)` = the existing updatePassword.
  AuthErrorCode APPENDS: otpSendFailed, otpInvalid (server-side, distinct
  from the demo otpWrong), sessionExpired. l10n: ~18 new keys AR/EN
  (granted append-only bump pattern).
- **shop**: router redirect + 2 new pages (forgot_password, sign_up) +
  login links. Passkeys/account pages untouched.

## Phases (each = one commit + full gates; ledger 1154)
- **Task A (PM)**: live probe — otp send (real inbox = owner's admin),
  verify with a wrong code (pin the error body), confirm create_user:false
  does NOT create accounts (probe a fresh random address → expect 200 but
  no user row / or documented behavior). Contract into the spec.
- **Task B (executor)**: package layer (G2 interceptor + G1 restore + G3
  client/repo methods + error codes + l10n).
- **Task C (executor)**: router redirect + the 2 pages + login links.
- **Task D (executor test session)**: coverage + NEW baseline.
- **Task E (PM+owner)**: device E2E (kill+relaunch lands /home; >1h
  session survives via refresh; forgot-password full loop; self-signup
  full loop) + push window.

## Risks (disclosed)
- The router redirect is the FIRST house-wide auth gate — every frozen
  harness pumping pages WITHOUT the cubit/router interplay must stay green
  (redirect fires only at GoRouter level; widget tests pumping pages
  directly bypass it — verify per harness, disclose).
- OTP email deliverability depends on the project's mailer (probed Task A).
- restore() + redirect interplay = the boot race class (the 8a90898
  lesson): restoring state exists precisely so no emit is lost — the
  redirect reads state, never storage.
