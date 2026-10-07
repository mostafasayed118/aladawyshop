# ACCOUNT-FULL — Complete account feature for shop_app (design spec)

Date: 2026-10-07 | Owner-approved in chat (scope = ALL 4 items + design)
Status: APPROVED — campaign flow (PM probe → executor → PM gates)
Depends on: PASSKEY-AUTH (already landed, unpushed; spec:
docs/superpowers/specs/2026-10-07-passkey-auth-design.md)

## Scope (owner selected all four, 2026-10-07)

1. **Sign-out** — MISSING ENTIRELY today (discovered 2026-10-07:
   AuthCubit.logout() exists but NO shop UI calls it). Real server-side
   revoke + local clear + FCM unregister (listener already wired on
   AuthStatus.initial → stopFcmRegistration).
2. **Passkey management** — list enrolled passkeys
   ({id, friendly_name, created_at, last_used_at?}), rename (≤120 chars),
   delete. New page /account/passkeys. GoTrue client surface EXISTS
   (auth.passkey.list/update/delete); exact REST paths probe-verified
   before building (Task A discipline = PASSKEY Task 1).
3. **Change password** — GoTrue PUT /auth/v1/user {password} (Bearer),
   new + confirm fields, min length mirrored from the sign-up rules.
4. **Profile** — GET /auth/v1/user on open (display_name from
   user_metadata — the chat convention — + email + created_at "member
   since"); display-name edit via PUT /auth/v1/user {data:{display_name}}.

## Architecture

### account_page.dart becomes a HUB
```
account_page (hub)
├── identity: display_name (fallback email) + email + member-since
│     (GET /auth/v1/user at open; offline-JWT email stays the fallback)
├── profile: edit display-name dialog → PUT /auth/v1/user {data}
├── security section:
│   ├── add passkey (existing tile, unchanged behavior)
│   ├── "my passkeys" → passkeys_page (new pushed route)
│   └── change password dialog → PUT /auth/v1/user {password}
├── SyncBanner (existing, untouched)
└── sign-out ListTile (NEW, confirm dialog) → AuthCubit.logout()
```

### Layer responsibilities (house patterns)
- **adawy_core / SupabaseAuthClient** (thin Dio wrapper — no SDK):
  - `GoTrueUser` DTO (id, email, createdAt, display_name)
  - `Future<GoTrueUser> getUser({required String accessToken})` — GET /auth/v1/user
  - `Future<GoTrueUser> updateUser({required String accessToken, String? password, Map<String, Object?>? data})` — PUT /auth/v1/user (fields present only when supplied; BOTH in one call allowed)
  - `Future<List<PasskeyInfo>> passkeyList({required String accessToken})` + `passkeyRename({accessToken, passkeyId, friendlyName})` + `passkeyDelete({accessToken, passkeyId})` — **Task A PROBE-VERIFIED contract (2026-10-07, live, test session revoked after)**:
    - `GET  /auth/v1/passkeys` (apikey + Bearer) → 200, JSON array (0 rows for a fresh user), each item {id, friendly_name, created_at, last_used_at?}
    - `PATCH /auth/v1/passkeys/{passkeyId}` body {friendly_name} → 200; unknown id → 404 {error_code:"validation_failed"} (PUT/POST = 405 — PATCH is THE method)
    - `DELETE /auth/v1/passkeys/{passkeyId}` → 200; unknown id → 404 (same shape)
    - `GET /auth/v1/user` → full GoTrue user (user_metadata.display_name, created_at)
    - `PUT /auth/v1/user` body {password?|data?} → 200 updated user (no-op {data:{}} probe OK)
  - Error mapping: the established stable-token pattern
    (`auth.gotrue_*` / `auth.gotrue_passkey_<code>`); no server text.
- **adawy_auth / AuthRepository** — wrappers reading store.token() with
  the passkey_no_session-style guard; new AuthErrorCodes APPENDED:
  `accountUpdateFailed`, `accountLoadFailed`. Sign-out: logout() reads the
  token BEFORE store.clear(), calls backend.signOut best-effort (already
  exists, failure-safe), then clear + emit initial (unchanged semantics).
- **shop_app** — passkeys_page.dart (pushed, AdawyAppBar auto-back),
  dialogs inline (rename/name/password), sign-out confirm dialog.
  Realtime/notifications cubits untouched.

### State/cubit rules
Passkeys page owns its own Cubit (passkeys_cubit: loading/list/error/
inFlight) — NOT in the global AuthCubit (page-scoped state, house §4.9
state-file rule). Profile edits speak through the SAME cubit.

## l10n (granted append-only bump pattern)
~15 new AR/EN getters: signOut (+confirm title/cancel), myPasskeys,
passkeyLastUsed, passkeyRename (+save), passkeyDelete (+confirm title/
body + lastPasskeyWarning), passkeyDeleted, passkeyRenamed,
changePassword (+new/confirm/save/success), profileEditName (+save),
memberSince, accountUpdateFailed, accountLoadFailed. Parity pins bump
disclosed per pin.

## Known behaviors (documented, not bugs)
- Password change does NOT revoke other sessions (GoTrue default).
- Deleting the LAST passkey disables passkey sign-in until re-register
  (GoTrue documented) — the delete-confirm carries a dedicated warning.
- display_name JWT claim refreshes lazily (next token refresh); the UI
  reads the truth from GET /auth/v1/user, not the stale JWT.

## Phases (each = one commit + full gates; ledger currently 1108)

1. **Task A (PM)**: live probe — sign in as the existing test user,
   probe GET /auth/v1/passkeys (+rename/delete method+path discovery),
   PUT /auth/v1/user (both shapes), document the EXACT contract. No data
   mutations beyond a renamed-back friendly_name on a probe passkey (or
   zero-mutation if no passkey exists yet — path discovery via 404 bodies
   is enough; never create/delete real credentials).
2. **Task B (executor)**: package layer (core client methods + DTOs,
   repository wrappers, error codes, logout upgrade, l10n + parity bump).
3. **Task C (executor)**: shop UI (hub expansion, passkeys_page + cubit,
   dialogs, sign-out tile).
4. **Task D (executor test session)**: coverage for all of the above +
   NEW baseline ledger.
5. **Task E (PM+owner)**: device E2E (register passkey → manage →
   rename/delete → sign-out → FCM unregister → re-login by passkey) + push
   window (rides the PENDING passkey push batch).

## Risks (disclosed)
- Passkey management REST paths are NOT in the public docs — Task A
  probe-verified or the feature is descoped, never guessed.
- logout() semantic change (server revoke added) touches the gate flow —
  frozen auth tests (58) must stay green unchanged (best-effort revoke is
  null-backend-safe).
- The probe session = the live test user (SEC-07 dart-define posture);
  the pack-admin account is NOT used for probes.
