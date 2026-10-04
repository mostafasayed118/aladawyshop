// ignore_for_file: prefer_initializing_formals
// (constructor params are named for the call-site; fields keep the `_`
// prefix per file convention — the initializer list is intentional).
import 'package:adawy_core/adawy_core.dart';

/// Stable, locale-agnostic codes for admin sign-in failures (TASK T3 —
/// GoTrue/detail text never reaches the UI; the screen localizes the code
/// via the shared AppStrings getters).
enum PrintAdminAuthErrorCode { invalidCredentials, networkFallback }

/// Typed sign-in failure. [code] is the machine code the UI localizes —
/// no backend text or credentials ride on it.
class PrintAdminAuthException implements Exception {
  final PrintAdminAuthErrorCode code;
  const PrintAdminAuthException(this.code);
}

/// Session boundary for the print admin console (pack Task 5.7 pattern:
/// real Supabase Auth, identity = user account + RLS).
///
/// The access token lives in memory only. The refresh token persists in
/// platform secure storage — re-login is explicit and cheap, silent
/// background refresh across launches happens once via [restore].
abstract class PrintAdminAuth {
  /// Re-mints a session from the stored refresh token. True when the admin
  /// console can proceed straight to the quotes list.
  Future<bool> restore();

  /// Email + password sign-in. Throws [PrintAdminAuthException] on failure —
  /// the UI localizes [PrintAdminAuthErrorCode]; GoTrue's raw `detail` text
  /// never crosses this boundary.
  Future<void> signIn({required String email, required String password});

  /// Revokes server-side (best effort) and wipes local session state.
  Future<void> signOut();

  /// Current access token, or null when signed out / expired.
  Future<String?> accessToken();
}

/// Production implementation over [SupabaseAuthClient] + secure storage.
class SupabasePrintAdminAuth implements PrintAdminAuth {
  final SupabaseAuthClient _auth;
  final SecureStorageService _storage;
  String? _accessToken;

  SupabasePrintAdminAuth({
    required SupabaseAuthClient authClient,
    required SecureStorageService storage,
  }) : _auth = authClient,
       _storage = storage;

  @override
  Future<bool> restore() async {
    if (!await _storage.isSupabaseSession()) return false;
    final refresh = await _storage.refreshToken();
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final session = await _auth.refresh(refreshToken: refresh);
      return await _adopt(session);
    } on SupabaseAuthException {
      await _storage.clear();
      _accessToken = null;
      return false;
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final SupabaseSession session;
    try {
      session = await _auth.signInWithPassword(
        email: email,
        password: password,
      );
    } on SupabaseAuthException catch (e) {
      // Same classification as adawy_auth's login (TASK 34-S7): 400/401/422
      // are credential rejections; anything else (incl. no response) is
      // server/network trouble. No backend text escapes this boundary.
      throw PrintAdminAuthException(
        (e.statusCode == 400 || e.statusCode == 401 || e.statusCode == 422)
            ? PrintAdminAuthErrorCode.invalidCredentials
            : PrintAdminAuthErrorCode.networkFallback,
      );
    }
    await _adopt(session);
  }

  Future<bool> _adopt(SupabaseSession session) async {
    if (session.accessToken.isEmpty) return false;
    _accessToken = session.accessToken;
    await _storage.saveSupabaseSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
    );
    return true;
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut(accessToken: _accessToken ?? '');
    _accessToken = null;
    // print_app keeps nothing else in secure storage — the admin session is
    // the only resident, so a full clear is exactly a sign-out.
    await _storage.clear();
  }

  @override
  Future<String?> accessToken() async => _accessToken;
}
