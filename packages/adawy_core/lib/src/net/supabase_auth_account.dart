part of 'supabase_auth_client.dart';

// ── Account surface (ACCOUNT-FULL, 2026-10-07) ──
//
// Part of the SupabaseAuthClient library  NOT a standalone file  so the
// extension below keeps using the library-private `_headers` / error-token
// helpers (the same DioException → SupabaseAuthException discipline as the
// token grants) while the 500-line cap (house rule §8) stays honest.
// Endpoints probe-verified live by the PM (Task A, 2026-10-07):
// GET/PUT /auth/v1/user, GET /auth/v1/passkeys (200, JSON array  an empty
// array is valid), PATCH+DELETE /auth/v1/passkeys/{id} (PATCH is THE rename
// method  PUT/POST answer 405; an unknown id answers 404
// {error_code:"validation_failed"}).

/// The GoTrue user as returned by `GET/PUT /auth/v1/user` (ACCOUNT-FULL).
/// Parsed NULL-SAFE from an untrusted body: a missing/ill-typed field
/// degrades to null/empty, never a throw. [displayName] reads
/// `user_metadata.display_name` (the chat convention); [createdAt] feeds
/// the "member since" line (ISO-8601 → tryParse).
class GoTrueUser {
  final String id;
  final String email;
  final String? displayName;
  final DateTime? createdAt;

  const GoTrueUser({
    required this.id,
    required this.email,
    this.displayName,
    this.createdAt,
  });

  @override
  String toString() => 'GoTrueUser($id)'; // email stays out of diagnostics
}

/// One enrolled passkey  a `GET /auth/v1/passkeys` item, Task A contract:
/// `{id, friendly_name, created_at, last_used_at?}`. [lastUsedAt] is null
/// when the passkey has never authenticated (GoTrue omits the key).
class PasskeyInfo {
  final String id;
  final String? friendlyName;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;

  const PasskeyInfo({
    required this.id,
    this.friendlyName,
    this.createdAt,
    this.lastUsedAt,
  });
}

/// Account + passkey-MANAGEMENT endpoints. An extension (in-part) rather
/// than class members purely to hold the library under the 500-line cap —
/// call sites use them as ordinary `client.getUser(...)` methods.
extension SupabaseAccountApi on SupabaseAuthClient {
  /// `GET /auth/v1/user`  the full GoTrue user for the current session.
  Future<GoTrueUser> getUser({required String accessToken}) async {
    Response<Object> res;
    try {
      res = await dio.get<Object>(
        '$supabaseUrl/auth/v1/user',
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_messageFor(e), e.response?.statusCode);
    }
    final data = res.data;
    if (data is! Map) {
      throw const SupabaseAuthException('unexpected user response shape');
    }
    return _userFrom(data);
  }

  /// `PUT /auth/v1/user`  password and/or metadata update. Each field is
  /// included ONLY when supplied (GoTrue treats an absent key as
  /// "unchanged"); BOTH in one call is allowed. At least one is required —
  /// a bare PUT has no meaning (probe: the no-op `{data:{}}` shape is OK).
  Future<GoTrueUser> updateUser({
    required String accessToken,
    String? password,
    Map<String, Object?>? data,
  }) async {
    final hasPassword = password != null && password.isNotEmpty;
    if (!hasPassword && data == null) {
      throw ArgumentError(
        'updateUser needs a non-empty password or a data payload',
      );
    }
    Response<Object> res;
    try {
      res = await dio.put<Object>(
        '$supabaseUrl/auth/v1/user',
        data: {
          if (hasPassword) 'password': password,
          'data': ?data,
        },
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_messageFor(e), e.response?.statusCode);
    }
    final resData = res.data;
    if (resData is! Map) {
      throw const SupabaseAuthException('unexpected user response shape');
    }
    return _userFrom(resData);
  }

  /// `GET /auth/v1/passkeys`  the enrolled passkeys (probe: 200 with a
  /// JSON array; a fresh user answers an EMPTY array, never 404).
  Future<List<PasskeyInfo>> passkeyList({required String accessToken}) async {
    final res = await _getAccount(
      'passkeys',
      accessToken: accessToken,
      passkeyErrors: true,
    );
    final data = res.data;
    if (data is! List) {
      throw const SupabaseAuthException('unexpected passkey list shape');
    }
    return [
      for (final item in data)
        if (item is Map) _passkeyInfoFrom(item),
    ];
  }

  /// `PATCH /auth/v1/passkeys/{id}` body `{friendly_name}`  THE rename
  /// method (probe-verified; PUT/POST = 405).
  Future<void> passkeyRename({
    required String accessToken,
    required String passkeyId,
    required String friendlyName,
  }) async {
    await _mutateAccount(
      dio.patch<Object>(
        '$supabaseUrl/auth/v1/passkeys/$passkeyId',
        data: {'friendly_name': friendlyName},
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      ),
    );
  }

  /// `DELETE /auth/v1/passkeys/{id}`  200 on success, 404 (same stable
  /// 404 shape) for an unknown id.
  Future<void> passkeyDelete({
    required String accessToken,
    required String passkeyId,
  }) async {
    await _mutateAccount(
      dio.delete<Object>(
        '$supabaseUrl/auth/v1/passkeys/$passkeyId',
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      ),
    );
  }

  /// DELETE-ACCT-1: `POST /functions/v1/delete-account`  user-initiated
  /// account deletion (server side). The USER JWT is the payload authority
  /// (the function re-verifies it; anon/service keys are not users), so the
  /// body is deliberately an empty JSON object. EVERY failure maps to ONE
  /// stable diagnostic token (never the server body text) with the status
  /// code kept for logs/diagnostics, same DioException discipline as the
  /// token grants.
  Future<void> deleteAccount({required String accessToken}) async {
    try {
      await dio.post<Object>(
        '$supabaseUrl/functions/v1/delete-account',
        data: const <String, Object?>{},
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(
        'auth.delete_account_failed',
        e.response?.statusCode,
      );
    }
  }

  /// Shared GET for the account surface. [passkeyErrors] selects the
  /// passkey-shaped error mapping (the passkey paths carry GoTrue
  /// passkey error codes; /auth/v1/user does not).
  Future<Response<Object>> _getAccount(
    String path, {
    required String accessToken,
    required bool passkeyErrors,
  }) async {
    try {
      return await dio.get<Object>(
        '$supabaseUrl/auth/v1/$path',
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(
        passkeyErrors ? _passkeyManageMessageFor(e) : _messageFor(e),
        e.response?.statusCode,
      );
    }
  }

  /// Shared await+map for the mutating account calls (PATCH/DELETE): the
  /// request future is built by the caller and ONLY awaited here, so the
  /// DioException mapping stays in one place.
  Future<void> _mutateAccount(Future<Response<Object>> request) async {
    try {
      await request;
    } on DioException catch (e) {
      throw SupabaseAuthException(
        _passkeyManageMessageFor(e),
        e.response?.statusCode,
      );
    }
  }

  /// 404 refinement for the passkey-MANAGEMENT endpoints: the probe showed
  /// an unknown passkey id answers `404 {error_code: "validation_failed"}`
  ///  GoTrue's stable shape for a MISSING WEBAUTHN CREDENTIAL, distinct
  /// from a generic 404. The body text is untrusted: match the literal
  /// machine code only, emit the fixed token, never echo the body.
  String _passkeyManageMessageFor(DioException e) {
    if (e.response?.statusCode == 404) {
      final data = e.response?.data;
      final code = data is Map
          ? (data['error_code'] ?? data['code']) as String?
          : null;
      if (code == 'validation_failed') {
        return 'auth.gotrue_passkey_webauthn_credential_not_found';
      }
    }
    return _passkeyMessageFor(e);
  }

  GoTrueUser _userFrom(Map<dynamic, dynamic> data) {
    final metadata = data['user_metadata'];
    final createdAtRaw = data['created_at'];
    // REVIEW-FIX (F4): the same `is String` guard shape as id/email  an
    // ill-typed field degrades to null, never a hard-cast throw.
    final displayNameRaw = metadata is Map ? metadata['display_name'] : null;
    return GoTrueUser(
      id: data['id'] is String ? data['id'] as String : '',
      email: data['email'] is String ? data['email'] as String : '',
      displayName: displayNameRaw is String ? displayNameRaw : null,
      createdAt: createdAtRaw is String
          ? DateTime.tryParse(createdAtRaw)
          : null,
    );
  }

  PasskeyInfo _passkeyInfoFrom(Map<dynamic, dynamic> data) {
    DateTime? parsed(Object? raw) =>
        raw is String ? DateTime.tryParse(raw) : null;
    // REVIEW-FIX (F4): guard shape, not a cast  ill-typed/absent
    // friendly_name parses to null (GoTrue omits the key legitimately).
    final nameRaw = data['friendly_name'];
    return PasskeyInfo(
      id: data['id'] is String ? data['id'] as String : '',
      friendlyName: nameRaw is String ? nameRaw : null,
      createdAt: parsed(data['created_at']),
      lastUsedAt: parsed(data['last_used_at']),
    );
  }
}
