part of 'auth_repository.dart';

// ── Account wrappers (ACCOUNT-FULL, 2026-10-07) ──
//
// Part of the auth_repository library  not a standalone file  so the
// extension shares the library's scope while the 500-line cap (house rule
// §8) stays honest. Discipline mirrors the passkey wrappers verbatim:
// stable-token AuthFailures only  no backend text, no credential echo,
// nothing ever thrown out of the Either contract.

extension AccountRepository on AuthRepository {
  /// Shared runner for the account endpoints: resolves the backend + the
  /// persisted token (a demo/absent session fails closed with the SAME
  /// no-session shape as the passkey flow), then maps a
  /// SupabaseAuthException to the given stable failure. Never throws.
  Future<Either<AuthFailure, T>> _accountCall<T>(
    Future<T> Function(SupabaseAuthClient backend, String accessToken) fn, {
    required String failToken,
    AuthErrorCode failCode = AuthErrorCode.accountUpdateFailed,
  }) async {
    final backend = auth;
    final accessToken = backend == null ? null : await store.token();
    if (backend == null || accessToken == null || accessToken.isEmpty) {
      return Left(
        AuthFailure('auth.passkey_no_session', code: failCode),
      );
    }
    try {
      return Right(await fn(backend, accessToken));
    } on SupabaseAuthException {
      return Left(AuthFailure(failToken, code: failCode));
    }
  }

  /// The shared empty-mutation guard: the repo refuses a no-op update
  /// client-side (min-length / 120-char rules live in the UI, mirroring
  /// the sign-up split).
  Either<AuthFailure, T> _emptyUpdateFailure<T>() => const Left(
    AuthFailure(
      'auth.account_update_failed',
      code: AuthErrorCode.accountUpdateFailed,
    ),
  );

  /// ACCOUNT-FULL profile read  id / email / display_name / member-since.
  Future<Either<AuthFailure, GoTrueUser>> getUserAccount() => _accountCall(
    (backend, accessToken) => backend.getUser(accessToken: accessToken),
    failToken: 'auth.account_load_failed',
    failCode: AuthErrorCode.accountLoadFailed,
  );

  /// Password change (PUT /auth/v1/user {password}). The min-length rule
  /// lives in the UI (mirrors sign-up); the repo guards only the EMPTY case.
  Future<Either<AuthFailure, void>> updatePassword(String newPassword) {
    if (newPassword.isEmpty) {
      return Future.value(_emptyUpdateFailure());
    }
    return _accountCall(
      (backend, accessToken) =>
          backend.updateUser(accessToken: accessToken, password: newPassword),
      failToken: 'auth.account_update_failed',
    );
  }

  /// Display-name edit (PUT /auth/v1/user {data:{display_name}}  the
  /// chat-convention field), trimmed + non-empty.
  Future<Either<AuthFailure, void>> updateDisplayName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return Future.value(_emptyUpdateFailure());
    }
    return _accountCall(
      (backend, accessToken) => backend.updateUser(
        accessToken: accessToken,
        data: {'display_name': trimmed},
      ),
      failToken: 'auth.account_update_failed',
    );
  }

  /// Enrolled passkeys (GET /auth/v1/passkeys  an empty array is valid).
  Future<Either<AuthFailure, List<PasskeyInfo>>> listPasskeys() =>
      _accountCall(
        (backend, accessToken) =>
            backend.passkeyList(accessToken: accessToken),
        failToken: 'auth.account_load_failed',
        failCode: AuthErrorCode.accountLoadFailed,
      );

  /// Rename (PATCH /auth/v1/passkeys/{id} {friendly_name}).
  Future<Either<AuthFailure, void>> renamePasskey(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return Future.value(_emptyUpdateFailure());
    }
    return _accountCall(
      (backend, accessToken) => backend.passkeyRename(
        accessToken: accessToken,
        passkeyId: id,
        friendlyName: trimmed,
      ),
      failToken: 'auth.account_update_failed',
    );
  }

  /// Delete (DELETE /auth/v1/passkeys/{id}).
  Future<Either<AuthFailure, void>> deletePasskey(String id) => _accountCall(
    (backend, accessToken) =>
        backend.passkeyDelete(accessToken: accessToken, passkeyId: id),
    failToken: 'auth.account_update_failed',
  );

  // ── Password reset (AUTH-CYCLE G3, 2026-10-08, email-OTP flow) ──
  //
  // NOTE: these run BEFORE login (no session yet)  they deliberately do NOT
  // use [_accountCall] (which fails closed on a missing token). Same
  // discipline though: stable-token AuthFailures only, nothing ever thrown
  // out of the Either contract.
  //
  // verifyPasswordResetCode persists the session DIRECTLY
  // (`saveSupabaseSession` + `setOtpVerified(true)`)  a verified reset code
  // IS server auth, the same owner-ratified bypass class as the passkey
  // grant (P3's held-session semantics apply to the password grant only).

  /// G3 step 1: `POST /auth/v1/otp {email, create_user: false}`  the 6-digit
  /// code is emailed. Trim + non-empty guard; any backend failure collapses
  /// to ONE stable failure (the probe's otp_disabled/email_address_invalid
  /// distinction stays in the client's diagnostic token, not the UI).
  Future<Either<AuthFailure, void>> requestPasswordReset(String email) async {
    final backend = auth;
    final trimmed = email.trim();
    if (backend == null || trimmed.isEmpty) {
      return const Left(
        AuthFailure('auth.otp_send_failed', code: AuthErrorCode.otpSendFailed),
      );
    }
    try {
      await backend.sendEmailOtp(email: trimmed);
      return const Right(null);
    } on SupabaseAuthException catch (_) {
      return const Left(
        AuthFailure('auth.otp_send_failed', code: AuthErrorCode.otpSendFailed),
      );
    }
  }

  /// G3 step 2: verify the emailed code → FULL session, persisted directly
  /// (see the section note). Wrong/expired code → otpInvalid (ONE code for
  /// both  the UI copy covers them together).
  Future<Either<AuthFailure, SupabaseSession>> verifyPasswordResetCode(
    String email,
    String code,
  ) async {
    final backend = auth;
    if (backend == null) {
      return const Left(
        AuthFailure('auth.otp_invalid', code: AuthErrorCode.otpInvalid),
      );
    }
    try {
      // E8: trim both args (step 1 trims its email; a pasted code with
      // surrounding whitespace must verify the same as a typed one).
      final session = await backend.verifyEmailOtp(
        email: email.trim(),
        code: code.trim(),
      );
      // E4: a verified reset code persists directly (same bypass class as
      // the passkey grant) — discard any stale held session first so a
      // late gate completion cannot clobber it.
      discardPendingSession();
      await store.saveSupabaseSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      await store.setOtpVerified(true);
      return Right(session);
    } on SupabaseAuthException catch (_) {
      return const Left(
        AuthFailure('auth.otp_invalid', code: AuthErrorCode.otpInvalid),
      );
    }
  }

  /// G3 step 3 alias  the reset flow's final step IS the password change
  /// (PUT /auth/v1/user {password}); one vocabulary for the forgot-password
  /// pages, ZERO duplicate logic (delegates to [updatePassword]).
  Future<Either<AuthFailure, void>> completePasswordReset(String newPassword) =>
      updatePassword(newPassword);

  /// Best-effort SERVER-side revoke of the real session (POST
  /// /auth/v1/logout inside the client). TOKEN-IN-HAND contract: the caller
  /// (AuthCubit.logout) reads the live token BEFORE its store.clear() and
  /// hands it over  this method NEVER touches storage, so the racing wipe
  /// can no longer starve the revoke. A null/empty token (nothing to
  /// revoke), the demo-gate `demo_jwt_` prefix (not a JWT), or a null
  /// backend (demo build) = a silent no-op. NEVER THROWS  backend
  /// surprises collapse to a no-op.
  Future<void> signOutServer({String? token}) async {
    try {
      final backend = auth;
      if (backend == null || token == null || token.isEmpty) return;
      if (token.startsWith(SecureStorageService.demoTokenPrefix)) return;
      await backend.signOut(accessToken: token);
    } catch (_) {
      // Best-effort by contract  the local logout proceeds regardless.
    }
  }

  // ── Server-side account deletion (DELETE-ACCT-1, 2026-10-14) ──
  //
  // CONFIRM-FIRST contract: the caller (AuthCubit.deleteAccount) wipes the
  // local session ONLY on Right  on Left NOTHING is cleared. Unlike
  // [signOutServer] this is the destructive opposite of best-effort: every
  // blocked/failed path is a visible Left (no silent no-op could trick the
  // caller into wiping a session the server kept).

  /// Token-in-hand shape (mirrors [signOutServer]): the caller reads the
  /// live token BEFORE any wipe and hands it over  this method never
  /// touches storage. A null/empty token, the demo-gate `demo_jwt_` prefix
  /// (not a JWT: no server account to delete) or a null backend (demo
  /// build) all fail CLOSED with the same stable failure  the caller keeps
  /// the session (the shop row gates itself off demo posture anyway).
  /// Any backend throw maps to ONE stable token; server text never echoes.
  Future<Either<AuthFailure, void>> deleteAccountServer({String? token}) async {
    const failure = AuthFailure(
      'auth.account_delete_failed',
      code: AuthErrorCode.accountDeleteFailed,
    );
    final backend = auth;
    if (backend == null || token == null || token.isEmpty) {
      return const Left(failure);
    }
    if (token.startsWith(SecureStorageService.demoTokenPrefix)) {
      return const Left(failure);
    }
    try {
      await backend.deleteAccount(accessToken: token);
      return const Right(null);
    } on SupabaseAuthException {
      return const Left(failure);
    }
  }
}
