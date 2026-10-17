import 'package:adawy_core/adawy_core.dart' show AdawyLog;

import '../../chat/data/chat_database.dart';
import 'notifications_cache.dart';
import 'notifications_models.dart';
import 'notifications_transport.dart';

/// Notifications orchestration (NOTIF 2B-1): server→cache sync + the
/// pessimistic read receipt. The cache is the single read model  the cubit
/// watches it and the realtime feed writes it; nothing here is ever pushed
/// to the notifications table itself (the read receipt rides the RPC).
///
/// Auth arrives as INJECTED FUNCTIONS (the ChatAuthBoundary tear-offs —
/// member JWT + offline uid decode), never the storage object, so tests fake
/// the whole seam without platform channels.
class NotificationsRepository {
  final NotificationsTransport transport;
  final NotificationsCache cache;

  /// The signed-in member JWT resolver (`ChatAuthBoundary.accessToken`) —
  /// null (signed out) short-circuits both flows to a no-op.
  final Future<String?> Function() resolveToken;

  /// The auth uid resolver (the boundary's offline identity decode)  the
  /// client-side user filter re-asserted on top of RLS (null rides RLS
  /// alone).
  final Future<String?> Function() resolveUid;

  NotificationsRepository({
    required this.transport,
    required this.cache,
    required this.resolveToken,
    required this.resolveUid,
  });

  /// Fetch the signed-in user's rows (newest first) and mirror them into
  /// the cache. SILENT no-op on any failure (signed out / offline / HTTP
  /// error / malformed body  same silent posture as the chat transports):
  /// the cache keeps its rows and the next refresh retries.
  Future<void> syncFromServer() async {
    try {
      final token = await resolveToken();
      if (token == null || token.isEmpty) return;
      final uid = await resolveUid();
      final rows = await transport.fetchRows(token: token, userId: uid);
      await cache.upsertAll([
        for (final row in rows) NotificationEntity.fromJson(row),
      ]);
      // N-FIX-11 parity: the mirror never outgrows the fetch page — bound it
      // after every SUCCESSFUL sync (unread rows survive the trim).
      await cache.trimTo(NotificationsCache.keepRecent);
    } catch (e) {
      // Silent to the UX (the cache keeps its rows; the next refresh
      // retries) — with a diagnostic code (shop N-FIX-13 parity).
      AdawyLog.warning(
        'code=group.notif.sync_failed err=${e.runtimeType}',
        context: 'group.notifications',
      );
    }
  }

  /// PESSIMISTIC read receipt (PM decision, disclosed): the RPC runs FIRST
  /// and the cache is stamped only on success  a failure leaves the rows
  /// unread (silent; the next refresh re-attempts). No optimistic UI, no
  /// rollback machinery. Returns true when the receipt landed.
  Future<bool> markRead(List<String> ids) async {
    if (ids.isEmpty) return true;
    try {
      final token = await resolveToken();
      if (token == null || token.isEmpty) return false;
      await transport.markRead(ids: ids, token: token);
      await cache.markReadLocal(
        ids.toSet(),
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
      return true;
    } catch (e) {
      // Silent to the UX (rows stay unread; the next refresh retries) —
      // with a diagnostic code (shop N-FIX-13 parity).
      AdawyLog.warning(
        'code=group.notif.mark_read_failed err=${e.runtimeType}',
        context: 'group.notifications',
      );
      return false;
    }
  }

  // ── read model (the cubit watches these; realtime writes the cache) ──

  Stream<List<NotificationRow>> watchItems() => cache.watchItems();

  Stream<int> watchUnreadCount() => cache.watchUnreadCount();
}
