part of 'auth_repository.dart';

// ── Account wrappers (ACCOUNT-FULL, 2026-10-07) ──
//
// Part of the auth_repository library — not a standalone file — so the
// extension shares the library's scope while the 500-line cap (house rule
// §8) stays honest. Discipline mirrors the passkey wrappers verbatim:
// stable-token AuthFailures only — no backend text, no credential echo,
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
      return const Left(
        AuthFailure(
          'auth.passkey_no_session',
          code: AuthErrorCode.accountUpdateFailed,
        ),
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

  /// ACCOUNT-FULL profile read — id / email / display_name / member-since.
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

  /// Display-name edit (PUT /auth/v1/user {data:{display_name}} — the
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

  /// Enrolled passkeys (GET /auth/v1/passkeys — an empty array is valid).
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

  /// Best-effort SERVER-side revoke of the real session (POST
  /// /auth/v1/logout inside the client). AuthCubit.logout fires this
  /// fire-and-forget BEFORE store.clear(): the local sign-out (clear +
  /// initial emit) must never be blocked or delayed by the network, while
  /// the revoke still reads a LIVE token from storage. NEVER THROWS —
  /// storage/backend surprises collapse to a no-op.
  Future<void> signOutServer() async {
    try {
      final backend = auth;
      // A REAL session only: the demo-gate token is not a JWT and there is
      // nothing server-side to revoke for it.
      if (backend == null || !await store.isSupabaseSession()) return;
      final accessToken = await store.token();
      if (accessToken == null || accessToken.isEmpty) return;
      await backend.signOut(accessToken: accessToken);
    } catch (_) {
      // Best-effort by contract — the local logout proceeds regardless.
    }
  }
}
