import 'dart:async';

import 'notifications_cache_sink.dart';
import 'notifications_models.dart';
import 'notifications_realtime_socket.dart';

/// App-local notifications realtime service (NOTIF N-DATA): subscribes
/// postgres_changes on public.notifications (user_id eq-filter on top of
/// RLS) with the member JWT and mirrors every received row into the local
/// Drift cache — the live badge rides the cache watch, no polling.
/// Idempotent per user (the cubit may load() more than once per session);
/// [stop] is restart-safe; [dispose] is terminal. The cache write rides the
/// NotificationsCacheSink interface (A2) — each app's NotificationsCache
/// implements it; reads stay app-local.
class NotificationsRealtimeService {
  final NotificationsRealtimeSocket socket;
  final NotificationsCacheSink cache;

  String? _userId;
  NotificationsRealtimeSubscription? _sub;

  NotificationsRealtimeService({required this.socket, required this.cache});

  /// Signs the socket in and subscribes this user's feed. Idempotent per
  /// user — a repeat start for the SAME user is a no-op; a NEW user
  /// re-subscribes.
  Future<void> start({
    required String userId,
    required String accessToken,
  }) async {
    await socket.setAuth(accessToken);
    if (_sub != null && _userId == userId) return;
    await _sub?.cancel();
    _userId = userId;
    _sub = socket.subscribeUserNotifications(
      userId: userId,
      onChange: (row) => _onRow(NotificationEntity.fromJson(row)),
    );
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
  }

  void _onRow(NotificationEntity e) {
    // A cache failure must never take down the realtime stream (same
    // posture as the chat realtime service's _cacheWrite).
    if (_disposed) return;
    cache.upsert(e).catchError((_) {});
  }
}
