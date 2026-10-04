import 'package:dio/dio.dart';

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
/// response carries the user but NO tokens — [needsEmailConfirmation] is true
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
/// FORBIDDEN here — it would bypass RLS and this binary ships to devices.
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
        'ever carry the publishable anon key — RLS is the security boundary.',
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

  /// `POST /auth/v1/signup` — customer self-service (group_app G4a).
  ///
  /// [userData] lands in the user's `raw_user_meta_data` (GoTrue `data`
  /// param) — the chat tables read `display_name` from there server-side.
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

  /// `POST /auth/v1/logout` — revokes the refresh token server-side.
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
    final token = data['access_token'] as String?;
    if (token == null || token.isEmpty) {
      throw const SupabaseAuthException(
        'auth response carried no access_token',
      );
    }
    final user = data['user'];
    return SupabaseSession(
      accessToken: token,
      refreshToken: (data['refresh_token'] as String?) ?? '',
      userId: user is Map ? (user['id'] as String? ?? '') : '',
      email: user is Map ? (user['email'] as String? ?? '') : '',
      expiresIn: (data['expires_in'] as num?)?.toInt() ?? 0,
    );
  }

  /// Maps a GoTrue/Dio failure to a STABLE DIAGNOSTIC TOKEN — same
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
