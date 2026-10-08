import 'package:dio/dio.dart';

import 'supabase_auth_client.dart';
import '../security/secure_storage_service.dart';

/// Attaches `Authorization: Bearer <token>` when a session exists.
/// Runs first in the chain so every downstream interceptor (and the server)
/// sees an authenticated request. Missing token = anonymous request, never an
/// error — public endpoints (catalog pull) must work without login.
///
/// AUTH-CYCLE G2 (2026-10-08): an optional reactive 401 recovery — when an
/// [SupabaseAuthClient] is injected, a 401 from a NON-auth endpoint triggers
/// a SINGLE-FLIGHT refresh (`refresh` grant), the session is re-persisted and
/// the original request is retried ONCE with the new token in hand. With no
/// client injected the refresh path is ABSENT and a 401 behaves exactly as
/// before: the response error is surfaced untouched. No timers — refresh
/// happens only when a live 401 demands it.
class AuthInterceptor extends Interceptor {
  final SecureStorageService _storage;

  /// Null = refresh path absent (demo builds, existing compositions).
  final SupabaseAuthClient? authClient;

  /// Invoked when the refresh grant fails (revoked/expired refresh token) =
  /// SESSION DEAD: storage is cleared and the app is expected to land the
  /// user back on sign-in. Never called with token material; guarded against
  /// throwing. Null = storage still cleared, error surfaced as-is.
  final void Function()? onSessionDead;

  /// SINGLE-FLIGHT lock: the in-flight refresh future, or null. Concurrent
  /// 401s await THE SAME future instead of racing their own refresh grants
  /// (a plain field lock — no QueuedInterceptor, which would serialize all
  /// traffic). Nulled in a `whenComplete` (the future-equivalent of
  /// finally) so the NEXT dead session can start a fresh refresh.
  Future<String?>? _refreshInFlight;

  /// Marks the ONE automatic retry so its own (second) 401 surfaces instead
  /// of re-entering the refresh path — never a loop.
  static const _retryExtraKey = 'adawy_auth_retried';

  AuthInterceptor(
    this._storage, {
    this.authClient,
    this.onSessionDead,
  });

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.token();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final notAuthed401 =
        err.response?.statusCode != 401 ||
        authClient == null ||
        options.extra[_retryExtraKey] == true ||
        _isAuthPath(options);
    if (notAuthed401) {
      handler.next(err);
      return;
    }
    // TOKEN-IN-HAND (binding lesson 8a90898): the new token comes back from
    // the single-flight future as a PARAMETER — the retry below never
    // re-reads storage across the refresh await.
    final newToken = await _refreshOnce();
    if (newToken == null) {
      await _handleSessionDead();
      // The original 401 passes through — the caller sees the failure.
      handler.next(err);
      return;
    }
    try {
      options.extra[_retryExtraKey] = true;
      options.headers['Authorization'] = 'Bearer $newToken';
      // Full-chain retry (dio.fetch re-runs every interceptor). A second 401
      // hits the [_retryExtraKey] guard at the top and surfaces here —
      // surfaced, never looped.
      final response = await authClient!.dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryErr) {
      handler.next(retryErr);
    } catch (_) {
      handler.next(err);
    }
  }

  /// Auth endpoints never trigger (or receive) a refresh — the token/verify/
  /// logout calls themselves answer 400/401 by contract; refreshing there
  /// would loop.
  bool _isAuthPath(RequestOptions options) =>
      options.path.contains('/auth/v1/') ||
      options.uri.toString().contains('/auth/v1/');

  /// SINGLE-FLIGHT: the first 401 opens the refresh; every concurrent 401
  /// awaits the SAME future (plain field lock). The lock is released in a
  /// `whenComplete` so a later session can start a fresh refresh.
  Future<String?> _refreshOnce() {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    return _refreshInFlight = _doRefresh().whenComplete(
      () => _refreshInFlight = null,
    );
  }

  /// One refresh-grant attempt. Returns the NEW access token (already
  /// persisted), or null = SESSION DEAD (no refresh token / the grant
  /// failed — revoked, expired, or the network ate it). Never throws.
  Future<String?> _doRefresh() async {
    try {
      final refreshToken = await _storage.refreshToken();
      if (refreshToken == null || refreshToken.isEmpty) return null;
      final session = await authClient!.refresh(refreshToken: refreshToken);
      // Persist BEFORE returning: the retried request (and any request
      // racing it through onRequest) must read the NEW token from storage.
      await _storage.saveSupabaseSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      return session.accessToken;
    } catch (_) {
      return null;
    }
  }

  /// SESSION DEAD: wipe every stored secret, then notify the app. Both steps
  /// are guarded — an interceptor must never throw into the Dio error path.
  Future<void> _handleSessionDead() async {
    try {
      await _storage.clear();
    } catch (_) {
      // Storage already gone/unavailable — the sign-out posture stands.
    }
    final callback = onSessionDead;
    if (callback != null) {
      try {
        callback();
      } catch (_) {
        // Listener failures never break the error pass-through.
      }
    }
  }
}
