import 'dart:async';

import '../logging/adawy_log.dart';
import 'notifications_cache_sink.dart';
import 'notifications_models.dart';
import 'notifications_realtime_socket.dart';

/// App-local notifications realtime service (NOTIF N-DATA): subscribes
/// postgres_changes on public.notifications (user_id eq-filter on top of
/// RLS) with the member JWT and mirrors every received row into the local
/// Drift cache  the live badge rides the cache watch, no polling.
/// Idempotent per user (the cubit may load() more than once per session);
/// [stop] is restart-safe; [dispose] is terminal. The cache write rides the
/// NotificationsCacheSink interface (A2)  each app's NotificationsCache
/// implements it; reads stay app-local.
class NotificationsRealtimeService {
  final NotificationsRealtimeSocket socket;
  final NotificationsCacheSink cache;

  String? _userId;
  String? _lastToken;
  NotificationsRealtimeSubscription? _sub;

  NotificationsRealtimeService({required this.socket, required this.cache});

  /// Signs the socket in and subscribes this user's feed. Idempotent per
  /// user  a repeat start for the SAME user is a no-op; a NEW user
  /// re-subscribes. The token is retained for [resubscribe].
  Future<void> start({
    required String userId,
    required String accessToken,
  }) async {
    _lastToken = accessToken;
    await socket.setAuth(accessToken);
    if (_sub != null && _userId == userId) return;
    await _sub?.cancel();
    _userId = userId;
    _sub = socket.subscribeUserNotifications(
      userId: userId,
      onChange: (row) => _onRow(NotificationEntity.fromJson(row)),
    );
  }

  /// N-AUD-2 recovery path: re-runs [start] for the CURRENT user after a
  /// dead channel (channelError/timedOut). With no [accessToken] the
  /// retained `_lastToken` is reused  the APP should supply a FRESH token,
  /// because the retained one may be the expired one that caused the error.
  /// No-op before any [start] (no uid), after [dispose], or with no token
  /// available; [stop] keeps it restart-safe, [dispose] stays terminal.
  Future<void> resubscribe({String? accessToken}) async {
    final uid = _userId;
    if (uid == null || _disposed) return;
    final token = accessToken ?? _lastToken;
    if (token == null) return;
    await stop();
    await start(userId: uid, accessToken: token);
  }

  /// Sign-out / teardown: drop the subscription + unauth the socket.
  /// Restart-safe: [start] works again afterwards.
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _userId = null;
    await socket.setAuth(null);
  }

  bool _disposed = false;

  /// TERMINAL teardown: [stop] first. After this the service is dead for
  /// good; later events are no-ops (the cache write is fire-and-forget and
  /// the guard below skips re-subscribing).
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    // N-AUD-9: [stop] stays WARM (restart-safe  no close), so the terminal
    // teardown closes the socket itself: an authenticated WebSocket must
    // not stay open after sign-out for the whole process. Best-effort 
    // the terminal path never throws past the guard.
    try {
      await socket.close();
    } catch (e) {
      AdawyLog.warning(
        'code=notif.realtime_close_failed err=${e.runtimeType}',
        context: 'notifications.realtime',
      );
    }
  }

  void _onRow(NotificationEntity e) {
    // A cache failure must never take down the realtime stream (same
    // posture as the chat realtime service's _cacheWrite).
    if (_disposed) return;
    cache.upsert(e).catchError((_) {});
  }
}
