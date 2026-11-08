import 'package:dio/dio.dart';

// ACCOUNT-FULL (2026-10-07): the user/passkey-management surface lives in a
// part of this library so the extension there keeps the private helpers —
// see supabase_auth_account.dart (500-line cap, house rule §8).
part 'supabase_auth_account.dart';

// MFA (2026-11-07): the TOTP factors surface is its own part for the same
// reason — it needs this library's private helpers (_headers, _sessionFrom,
// _messageFor) without widening the client class.
part 'supabase_auth_mfa.dart';

/// Outcome of a password sign-in.
///
/// Holds the access token (sent as `Authorization: Bearer …`) and the refresh
/// token Supabase issues alongside it. Both are secrets: they belong in
/// `flutter_secure_storage`, never in shared_preferences.
class SupabaseSession {
  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;

  /// Seconds until [accessToken] expires (Supabase returns 3600 by default).
  final int expiresIn;

  const SupabaseSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
    required this.expiresIn,
  });

  @override
  String toString() =>
      'SupabaseSession(user: $userId, expiresIn: ${expiresIn}s)'; // no tokens
}

/// Outcome of `POST /auth/v1/signup` (customer self-service, G4a).
///
/// When the project requires email confirmation (Supabase default), the
/// response carries the user but NO tokens  [needsEmailConfirmation] is true
/// and the UI shows the "verify your email" state. With auto-confirm a full
/// session comes back in [session] and the caller can persist it directly.
class SupabaseSignUpResult {
  final SupabaseSession? session;
  final bool needsEmailConfirmation;

  const SupabaseSignUpResult({
    required this.session,
    required this.needsEmailConfirmation,
  });
}

/// WebAuthn ceremony inputs for one passkey step (GoTrue experimental
/// passkeys). [challengeId] ties the client ceremony to the server-side
/// challenge  it must be echoed back in the matching verify call. [options]
/// is the raw `PublicKeyCredentialCreationOptions` /
/// `PublicKeyCredentialRequestOptions` JSON (base64url fields, `rp`/`user`/
/// `challenge`…), passed through verbatim to the platform authenticator.
class SupabasePasskeyOptions {
  final String challengeId;
  final Map<String, Object?> options;

  const SupabasePasskeyOptions({
    required this.challengeId,
    required this.options,
  });
}

/// Typed failure wrapping a GoTrue/Dio error (mirrors `AuthFailure` in
/// adawy_auth).
///
/// [message] is a STABLE DIAGNOSTIC TOKEN (e.g. `auth.gotrue_credentials`) —
/// never rendered, never carries server text. Callers branch on [statusCode]
/// (or map it to an `AuthErrorCode` upstream); UI text comes from l10n.
class SupabaseAuthException implements Exception {
  final String message;
  final int? statusCode;
  const SupabaseAuthException(this.message, [this.statusCode]);

  @override
  String toString() => 'SupabaseAuthException($statusCode): $message';
}

/// Supabase GoTrue sign-in over plain Dio.
///
/// Deliberately does NOT depend on `supabase_flutter`: the app only needs the
/// password grant and the refresh grant, both of which are two POSTs to
/// `/auth/v1/token`. Keeping it on the already-injected Dio means the same
/// interceptor chain, timeouts and retry policy apply, and the app carries no
/// extra native dependency.
///
/// The `anon` key rides in the `apikey` header. The `service_role` key is
/// FORBIDDEN here  it would bypass RLS and this binary ships to devices.
class SupabaseAuthClient {
  final Dio dio;

  /// Project root, e.g. `https://<ref>.supabase.co` (no trailing slash).
  final String supabaseUrl;

  /// Publishable/anon key. Never the secret key.
  final String anonKey;

  SupabaseAuthClient({
    required this.dio,
    required String supabaseUrl,
    required String anonKey,
  }) : supabaseUrl = supabaseUrl.endsWith('/')
           ? supabaseUrl.substring(0, supabaseUrl.length - 1)
           : supabaseUrl,
       anonKey = anonKey {
    if (anonKey.isEmpty) {
      throw ArgumentError.value(anonKey, 'anonKey', 'must not be empty');
    }
    final lower = anonKey.toLowerCase();
    if (lower.contains('service_role') || lower.contains('secret')) {
      throw ArgumentError(
        'anonKey looks like a service_role/secret key. The client must only '
        'ever carry the publishable anon key  RLS is the security boundary.',
      );
    }
  }

  Map<String, String> get _headers => {
    'apikey': anonKey,
    'Content-Type': 'application/json',
  };

  /// `POST /auth/v1/token?grant_type=password`
  Future<SupabaseSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final res = await _postToken({
      'grant_type': 'password',
      'email': email.trim(),
      'password': password,
    }, 'grant_type=password');
    return _sessionFrom(res);
  }

  /// `POST /auth/v1/signup`  customer self-service (group_app G4a).
  ///
  /// [userData] lands in the user's `raw_user_meta_data` (GoTrue `data`
  /// param)  the chat tables read `display_name` from there server-side.
  /// Does NOT touch storage: the caller decides what a "signed up" state
  /// means (email-verification pending vs an adopted session).
  Future<SupabaseSignUpResult> signUp({
    required String email,
    required String password,
    Map<String, Object?> userData = const {},
  }) async {
    Response<Object> res;
    try {
      res = await dio.post<Object>(
        '$supabaseUrl/auth/v1/signup',
        data: {'email': email.trim(), 'password': password, 'data': userData},
        options: Options(headers: _headers),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_messageFor(e), e.response?.statusCode);
    }
    final data = res.data;
    if (data is! Map) {
      throw const SupabaseAuthException('unexpected signup response shape');
    }
    final token = data['access_token'] as String?;
    if (token != null && token.isNotEmpty) {
      return SupabaseSignUpResult(
        session: _sessionFrom(res),
        needsEmailConfirmation: false,
      );
    }
    return const SupabaseSignUpResult(
      session: null,
      needsEmailConfirmation: true,
    );
  }

  /// `POST /auth/v1/token?grant_type=refresh_token`
  Future<SupabaseSession> refresh({required String refreshToken}) async {
    final res = await _postToken({
      'grant_type': 'refresh_token',
      'refresh_token': refreshToken,
    }, 'grant_type=refresh_token');
    return _sessionFrom(res);
  }

  /// `POST /auth/v1/otp`  email magic-OTP send (G3 forgot-password step 1).
  ///
  /// PROBE-VERIFIED live (Task A, 2026-10-08): unknown user → 422
  /// `otp_disabled` (create_user: false  the send NEVER mints accounts);
  /// invalid domain → 400 `email_address_invalid`; known user → 200 and the
  /// 6-digit code is emailed.
  Future<void> sendEmailOtp({required String email}) async {
    try {
      await dio.post<Object>(
        '$supabaseUrl/auth/v1/otp',
        data: {'email': email.trim(), 'create_user': false},
        options: Options(headers: _headers),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_otpMessageFor(e), e.response?.statusCode);
    }
  }

  /// `POST /auth/v1/verify`  email OTP verification (G3 step 2). Returns the
  /// FULL session JSON (same shape as the password grant): a verified reset
  /// code IS server auth  the caller persists it directly (the same
  /// owner-ratified bypass class as the passkey grant).
  ///
  /// PROBE-VERIFIED live: wrong/expired code → 403 `otp_expired`.
  Future<SupabaseSession> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    Response<Object> res;
    try {
      res = await dio.post<Object>(
        '$supabaseUrl/auth/v1/verify',
        data: {'type': 'email', 'email': email.trim(), 'token': code.trim()},
        options: Options(headers: _headers),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_otpMessageFor(e), e.response?.statusCode);
    }
    return _sessionFrom(res);
  }

  /// GoTrue OTP error bodies carry the same machine `error_code` shape as the
  /// passkey endpoints  mapped to FIXED stable tokens (the body text is
  /// untrusted; only exact machine codes match, never echoed):
  /// `otp_disabled` → `auth.gotrue_otp_disabled`,
  /// `email_address_invalid` → `auth.gotrue_email_invalid`,
  /// `otp_expired` → `auth.gotrue_otp_invalid` (ONE token for wrong AND
  /// expired  the UI copy covers both). Anything else falls back to the
  /// generic status-code mapping. Never rendered  logs/diagnostics only.
  static const _otpErrorTokens = <String, String>{
    'otp_disabled': 'auth.gotrue_otp_disabled',
    'email_address_invalid': 'auth.gotrue_email_invalid',
    'otp_expired': 'auth.gotrue_otp_invalid',
  };

  String _otpMessageFor(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      final raw = data['error_code'] ?? data['code'];
      final code = raw is String ? raw : null;
      final token = code == null ? null : _otpErrorTokens[code];
      if (token != null) return token;
    }
    return _messageFor(e);
  }

  /// `POST /auth/v1/logout`  revokes the refresh token server-side.
  /// Best effort: a network failure here must never block a local sign-out.
  Future<void> signOut({required String accessToken}) async {
    try {
      await dio.post<Object>(
        '$supabaseUrl/auth/v1/logout',
        options: Options(
          headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
        ),
      );
    } on DioException {
      // Ignored on purpose (offline sign-out still clears local state).
    }
  }

  /// ── Passkeys (GoTrue experimental two-step REST API) ──
  ///
  /// Four endpoints, LIVE-VERIFIED 2026-10-07 (Task 1 probe):
  /// `registration/options` + `registration/verify` require a real user JWT
  /// (anon → 401); `authentication/options` accepts the apikey header only;
  /// `authentication/verify` returns the same session JSON as the password
  /// grant. The ceremony itself runs on-device via the injected
  /// `PasskeyAuthenticator` seam (adawy_auth)  this client only ships
  /// options/credential JSON.

  /// `POST /auth/v1/passkeys/registration/options`  creation options for
  /// the signed-in user ([accessToken] from secure storage, never a demo
  /// token: anon gets 401).
  Future<SupabasePasskeyOptions> passkeyRegistrationOptions({
    required String accessToken,
  }) async {
    final res = await _postPasskey(
      'registration/options',
      headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
    );
    return _passkeyOptionsFrom(res);
  }

  /// `POST /auth/v1/passkeys/registration/verify`  hands the attestation
  /// produced by the device ceremony back to GoTrue, which stores the new
  /// credential. [credential] is the WebAuthn
  /// `PublicKeyCredential` JSON ({id, rawId, response:{…}, type}).
  Future<void> passkeyVerifyRegistration({
    required String accessToken,
    required String challengeId,
    required Map<String, Object?> credential,
  }) async {
    await _postPasskey(
      'registration/verify',
      headers: {..._headers, 'Authorization': 'Bearer $accessToken'},
      body: {'challenge_id': challengeId, 'credential': credential},
    );
  }

  /// `POST /auth/v1/passkeys/authentication/options`  request options for
  /// an anonymous sign-in; apikey header ONLY (no Bearer  LIVE-VERIFIED
  /// 200 with `challenge_id` + `options.rpId`).
  Future<SupabasePasskeyOptions> passkeyAuthenticationOptions() async {
    final res = await _postPasskey('authentication/options', headers: _headers);
    return _passkeyOptionsFrom(res);
  }

  /// `POST /auth/v1/passkeys/authentication/verify`  exchanges the
  /// device's assertion for a FULL session (access + refresh token). This is
  /// the passkey grant: the WebAuthn ceremony carried the user verification,
  /// so the caller persists the session directly (no pending-gate semantics).
  Future<SupabaseSession> passkeyVerifyAuthentication({
    required String challengeId,
    required Map<String, Object?> credential,
  }) async {
    final res = await _postPasskey(
      'authentication/verify',
      headers: _headers,
      body: {'challenge_id': challengeId, 'credential': credential},
    );
    return _sessionFrom(res);
  }

  /// Shared POST for the four passkey endpoints. Errors map through
  /// [_passkeyMessageFor]  the same DioException → SupabaseAuthException
  /// pattern as the token grants, with passkey-shaped GoTrue bodies
  /// producing `auth.gotrue_passkey_<code>` tokens.
  Future<Response<Object>> _postPasskey(
    String path, {
    required Map<String, String> headers,
    Map<String, Object?>? body,
  }) async {
    try {
      return await dio.post<Object>(
        '$supabaseUrl/auth/v1/passkeys/$path',
        data: body,
        options: Options(headers: headers),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(
        _passkeyMessageFor(e),
        e.response?.statusCode,
      );
    }
  }

  SupabasePasskeyOptions _passkeyOptionsFrom(Response<Object> res) {
    final data = res.data;
    if (data is! Map) {
      throw const SupabaseAuthException('unexpected passkey options shape');
    }
    final rawChallenge = data['challenge_id'];
    final challengeId = rawChallenge is String ? rawChallenge : null;
    final options = data['options'];
    if (challengeId == null ||
        challengeId.isEmpty ||
        options is! Map ||
        options.isEmpty) {
      throw const SupabaseAuthException('unexpected passkey options shape');
    }
    return SupabasePasskeyOptions(
      challengeId: challengeId,
      options: _jsonReadyMap(options),
    );
  }

  /// GoTrue passkey error bodies carry a machine `error_code`/`code`
  /// (`passkey_disabled`, `webauthn_challenge_expired`,
  /// `webauthn_verification_failed`, …). The body TEXT is untrusted, so only
  /// a snake_case machine token is echoed forward as
  /// `auth.gotrue_passkey_<code>`; anything else falls back to the generic
  /// status-code mapping. Never rendered  logs/diagnostics only.
  static final RegExp _passkeyCodePattern = RegExp(r'^[a-z0-9_]{1,64}$');

  String _passkeyMessageFor(DioException e) {
    final status = e.response?.statusCode;
    if (status == 400 || status == 401) {
      final data = e.response?.data;
      if (data is Map) {
        final raw = data['error_code'] ?? data['code'];
        final code = raw is String ? raw : null;
        if (code != null && _passkeyCodePattern.hasMatch(code)) {
          return 'auth.gotrue_passkey_$code';
        }
      }
    }
    return _messageFor(e);
  }

  /// Normalizes a decoded JSON value so nested containers are plain
  /// `Map<String, Object?>` / `List<Object?>`  Dio's decoder usually
  /// produces that shape already, but the platform-authenticator factories
  /// hard-cast `rp`/`user` to `Map<String, dynamic>`, so a custom transport
  /// transformer must not be able to break that contract.
  static Map<String, Object?> _jsonReadyMap(Map<dynamic, dynamic> m) =>
      m.map((k, v) => MapEntry(k.toString(), _jsonReady(v)));

  static Object? _jsonReady(Object? v) {
    if (v is Map) return _jsonReadyMap(v);
    if (v is List) return v.map(_jsonReady).toList();
    return v;
  }

  Future<Response<Object>> _postToken(
    Map<String, Object?> body,
    String query,
  ) async {
    try {
      return await dio.post<Object>(
        '$supabaseUrl/auth/v1/token?$query',
        data: body,
        options: Options(headers: _headers),
      );
    } on DioException catch (e) {
      throw SupabaseAuthException(_messageFor(e), e.response?.statusCode);
    }
  }

  SupabaseSession _sessionFrom(Response<Object> res) {
    final data = res.data;
    if (data is! Map) {
      throw const SupabaseAuthException('unexpected auth response shape');
    }
    final rawToken = data['access_token'];
    final token = rawToken is String ? rawToken : null;
    if (token == null || token.isEmpty) {
      throw const SupabaseAuthException(
        'auth response carried no access_token',
      );
    }
    final user = data['user'];
    final rawRefresh = data['refresh_token'];
    final rawExpires = data['expires_in'];
    String strOf(Object? v) => v is String ? v : '';
    return SupabaseSession(
      accessToken: token,
      refreshToken: strOf(rawRefresh),
      userId: user is Map ? strOf(user['id']) : '',
      email: user is Map ? strOf(user['email']) : '',
      expiresIn: rawExpires is num ? rawExpires.toInt() : 0,
    );
  }

  /// Maps a GoTrue/Dio failure to a STABLE DIAGNOSTIC TOKEN  same
  /// information the old bilingual text carried, but machine-only: no UI
  /// strings, no echo of the server's error body (its text is untrusted).
  /// AuthRepository branches on the STATUS CODE only; this token is for
  /// logs/diagnostics.
  String _messageFor(DioException e) {
    switch (e.response?.statusCode) {
      case 400:
      case 401:
        return 'auth.gotrue_credentials';
      case 422:
        return 'auth.gotrue_email_unconfirmed';
      case 429:
        return 'auth.gotrue_rate_limited';
      case null:
        return 'auth.gotrue_network';
      default:
        return 'auth.gotrue_http_${e.response?.statusCode}';
    }
  }
}
