import 'package:adawy_core/adawy_core.dart' show NotificationsCacheSink;
import 'package:drift/drift.dart';

import '../../chat/data/chat_database.dart';
import 'notifications_models.dart';

/// Local notifications cache (NOTIF 2B-1): mirror server rows into the
/// group Drift db (ChatDatabase's `chat_notifications` table, schema v3).
/// The writers are the sync transport (server fetch) and the realtime feed;
/// the cubit reads through the watches below  the live badge is a cache
/// watch, never a poll.
class NotificationsCache implements NotificationsCacheSink {
  final ChatDatabase db;

  NotificationsCache(this.db);

  @override
  Future<void> upsert(NotificationEntity e) => db
      .into(db.chatNotifications)
      .insertOnConflictUpdate(
        ChatNotificationsCompanion.insert(
          id: e.id,
          companyId: Value(e.companyId),
          userId: e.userId,
          type: e.type,
          payload: Value(e.payloadJson),
          readAt: Value(e.readAt),
          createdAt: e.createdAt,
        ),
      );

  Future<void> upsertAll(Iterable<NotificationEntity> rows) async {
    for (final e in rows) {
      await upsert(e);
    }
  }

  /// The server page size (adawy_core fetchLimit) — the cache bound rides
  /// it so the mirror can never outgrow what a fresh sync would restore
  /// (N-FIX-11 parity with shop_app).
  static const keepRecent = 200;

  /// Bound the mirror to the newest [n] rows — delete rows older than the
  /// newest-N stamp, PRESERVING unread rows (a not-yet-read notification
  /// must never vanish because newer traffic pushed it out).
  Future<void> trimTo(int n) async {
    if (n <= 0) return;
    final newestN =
        db.select(db.chatNotifications)
          ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])
          ..limit(n);
    final kept = await newestN.get();
    if (kept.length < n) return; // under the bound — nothing to trim
    final cutoff = kept.last.createdAt;
    await (db.delete(db.chatNotifications)
          ..where(
            (tbl) =>
                tbl.createdAt.isSmallerThanValue(cutoff) &
                tbl.readAt.isNotNull(),
          ))
        .go();
  }

  /// Newest first  the list contract (the server page arrives in
  /// created_at desc order and the mirror preserves it).
  Stream<List<NotificationRow>> watchItems() =>
      (db.select(db.chatNotifications)
            ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
          .watch();

  /// The live-badge counter: rows with no read receipt.
  Stream<int> watchUnreadCount() {
    final countExp = db.chatNotifications.id.count();
    final query = db.chatNotifications.selectOnly()
      ..addColumns([countExp])
      ..where(db.chatNotifications.readAt.isNull());
    return query.watchSingle().map((r) => r.read(countExp) ?? 0);
  }

  /// The LOCAL half of the pessimistic read receipt: the RPC already
  /// succeeded, so stamp the rows now-ms (the next sync re-reads the
  /// server's own stamps). Only UNREAD rows flip  the unread count can
  /// only move down.
  Future<void> markReadLocal(
    Set<String> ids, {
    required int nowMs,
  }) async {
    if (ids.isEmpty) return;
    await (db.update(db.chatNotifications)
          ..where((tbl) => tbl.id.isIn(ids) & tbl.readAt.isNull()))
        .write(ChatNotificationsCompanion(readAt: Value(nowMs)));
  }

  /// Test/sign-out hygiene  wipe the mirror (the server is the truth).
  Future<void> clear() => db.delete(db.chatNotifications).go();
}
