part of 'supabase_auth_client.dart';

/// ── MFA (TOTP) — GoTrue factors API ──
///
/// Supabase MFA is a TWO-STEP, per-request ceremony:
///   1. `POST /auth/v1/factors` enrolls an unverified TOTP factor and returns
///      the shared secret + a QR (otpauth URI) the user scans;
///   2. `POST /auth/v1/factors/{id}/challenge` opens a challenge, and
///      `POST /auth/v1/factors/{id}/verify` exchanges the 6-digit code for a
///      session whose JWT carries `aal: 'aal2'`.
///
/// The `aal2` claim is what server-side policies check (`auth.jwt()->>'aal'`),
/// so this surface is the client half of the admin go-live gate. Nothing here
/// decides policy: the app switches the flow on only when the project has MFA
/// enabled, and the RLS migration is applied only after every privileged
/// account has enrolled (see docs/mfa-runbook.md).
///
/// Every method takes the caller's [accessToken] (from secure storage, never a
/// demo token: anon gets 401) and maps failures to [SupabaseAuthException]
/// with a stable token — no server body text is ever echoed (house rule).

/// One enrolled (or pending) second factor.
class SupabaseMfaFactor {
  final String id;
  final String friendlyName;

  /// `totp` today (the only factor the owner approved).
  final String factorType;

  /// `unverified` until the first successful challenge/verify, then
  /// `verified`.
  final String status;

  const SupabaseMfaFactor({
    required this.id,
    required this.friendlyName,
    required this.factorType,
    required this.status,
  });

  bool get isVerified => status == 'verified';

  factory SupabaseMfaFactor.fromMap(Map<dynamic, dynamic> m) {
    String str(Object? v) => v is String ? v : '';
    return SupabaseMfaFactor(
      id: str(m['id']),
      friendlyName: str(m['friendly_name']),
      factorType: str(m['factor_type']),
      status: str(m['status']),
    );
  }

  @override
  String toString() => 'SupabaseMfaFactor($factorType, $status)'; // never the secret
}

/// A freshly enrolled, NOT-yet-verified TOTP factor: [qrCode] is an SVG data
/// URI for the authenticator app and [secret] is the same key in base32 for
/// manual entry. Both are shown ONCE at enrollment; the server keeps neither.
class SupabaseMfaEnrollment {
  final String id;
  final String qrCode;
  final String secret;

  /// `otpauth://totp/...` URI (what the QR encodes).
  final String uri;

  const SupabaseMfaEnrollment({
    required this.id,
    required this.qrCode,
    required this.secret,
    required this.uri,
  });

  @override
  String toString() => 'SupabaseMfaEnrollment($id, redacted)';
}

/// The challenge handle a verify call needs (kept in memory for the ceremony).
class SupabaseMfaChallenge {
  final String id;
  final DateTime? expiresAt;

  const SupabaseMfaChallenge({required this.id, this.expiresAt});

  @override
  String toString() => 'SupabaseMfaChallenge($id)';
}

extension SupabaseMfaApi on SupabaseAuthClient {
  static const _factorsPath = '/auth/v1/factors';

  Map<String, String> _bearer(String accessToken) => {
    ..._headers,
    'Authorization': 'Bearer $accessToken',
  };

  /// `GET /auth/v1/factors` — every factor on the signed-in account.
  Future<List<SupabaseMfaFactor>> mfaFactors({
    required String accessToken,
  }) async {
    try {
      final res = await dio.get<Object>(
        '$supabaseUrl$_factorsPath',
        options: Options(headers: _bearer(accessToken)),
      );
      final data = res.data;
      if (data is! List) {
        throw const SupabaseAuthException('unexpected mfa factors shape');
      }
      return [
        for (final entry in data)
          if (entry is Map) SupabaseMfaFactor.fromMap(entry),
      ];
    } on DioException catch (e) {
      throw SupabaseAuthException(_mfaMessageFor(e), e.response?.statusCode);
    }
  }

  /// `POST /auth/v1/factors` `{factor_type: 'totp', friendly_name}` — starts
  /// enrollment. The returned factor stays `unverified` until the first
  /// [mfaVerify]; callers must not treat enrollment alone as protection.
  Future<SupabaseMfaEnrollment> mfaEnroll({
    required String accessToken,
    String friendlyName = 'Authenticator app',
  }) async {
    try {
      final res = await dio.post<Object>(
        '$supabaseUrl$_factorsPath',
        data: {'factor_type': 'totp', 'friendly_name': friendlyName},
        options: Options(headers: _bearer(accessToken)),
      );
      final data = res.data;
      if (data is! Map) {
        throw const SupabaseAuthException('unexpected mfa enroll shape');
      }
      final id = data['id'];
      final totp = data['totp'];
      if (id is! String || id.isEmpty || totp is! Map) {
        throw const SupabaseAuthException('unexpected mfa enroll shape');
      }
      String str(Object? v) => v is String ? v : '';
      final secret = str(totp['secret']);
      if (secret.isEmpty) {
        throw const SupabaseAuthException('mfa enroll carried no secret');
      }
      return SupabaseMfaEnrollment(
        id: id,
        qrCode: str(totp['qr_code']),
        secret: secret,
        uri: str(totp['uri']),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_mfaMessageFor(e), e.response?.statusCode);
    }
  }

  /// `POST /auth/v1/factors/{id}/challenge` — opens the 5-minute challenge a
  /// verify call consumes.
  Future<SupabaseMfaChallenge> mfaChallenge({
    required String accessToken,
    required String factorId,
  }) async {
    try {
      final res = await dio.post<Object>(
        '$supabaseUrl$_factorsPath/$factorId/challenge',
        data: const <String, Object?>{},
        options: Options(headers: _bearer(accessToken)),
      );
      final data = res.data;
      if (data is! Map) {
        throw const SupabaseAuthException('unexpected mfa challenge shape');
      }
      final id = data['id'];
      if (id is! String || id.isEmpty) {
        throw const SupabaseAuthException('unexpected mfa challenge shape');
      }
      final rawExpires = data['expires_at'];
      return SupabaseMfaChallenge(
        id: id,
        expiresAt: rawExpires is num
            ? DateTime.fromMillisecondsSinceEpoch(
                (rawExpires * 1000).round(),
                isUtc: true,
              )
            : null,
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_mfaMessageFor(e), e.response?.statusCode);
    }
  }

  /// `POST /auth/v1/factors/{id}/verify` `{challenge_id, code}` — the code is
  /// the 6-digit TOTP the user typed. Success returns a NEW session whose JWT
  /// carries `aal: 'aal2'`; the caller persists it exactly like a password
  /// grant (same [SupabaseSession] shape, same secure storage).
  Future<SupabaseSession> mfaVerify({
    required String accessToken,
    required String factorId,
    required String challengeId,
    required String code,
  }) async {
    try {
      final res = await dio.post<Object>(
        '$supabaseUrl$_factorsPath/$factorId/verify',
        data: {'challenge_id': challengeId, 'code': code},
        options: Options(headers: _bearer(accessToken)),
      );
      return _sessionFrom(res);
    } on DioException catch (e) {
      throw SupabaseAuthException(_mfaMessageFor(e), e.response?.statusCode);
    }
  }

  /// `DELETE /auth/v1/factors/{id}` — removes a factor (the recovery path for
  /// a lost authenticator; still requires a valid session).
  Future<void> mfaUnenroll({
    required String accessToken,
    required String factorId,
  }) async {
    try {
      await dio.delete<Object>(
        '$supabaseUrl$_factorsPath/$factorId',
        options: Options(headers: _bearer(accessToken)),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_mfaMessageFor(e), e.response?.statusCode);
    }
  }

  /// GoTrue MFA error bodies carry a machine `error_code`/`code`
  /// (`mfa_factor_name_conflict`, `mfa_verification_failed`,
  /// `mfa_challenge_expired`, `insufficient_aal`, `mfa_factor_not_found`, …).
  /// Only a snake_case token is forwarded as `auth.gotrue_mfa_<code>`;
  /// anything else falls back to the generic status mapping. Never rendered —
  /// logs/diagnostics only.
  static final RegExp _mfaCodePattern = RegExp(r'^[a-z0-9_]{1,64}$');

  String _mfaMessageFor(DioException e) {
    final status = e.response?.statusCode;
    if (status == 400 ||
        status == 401 ||
        status == 403 ||
        status == 404 ||
        status == 422) {
      final data = e.response?.data;
      if (data is Map) {
        final raw = data['error_code'] ?? data['code'];
        final code = raw is String ? raw : null;
        if (code != null && _mfaCodePattern.hasMatch(code)) {
          return 'auth.gotrue_mfa_$code';
        }
      }
    }
    return _messageFor(e);
  }
}
