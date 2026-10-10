import 'package:adawy_core/adawy_core.dart' show NotificationsCacheSink;
import 'package:drift/drift.dart';

import '../../../data/database/app_database.dart';
import 'notifications_models.dart';

/// Local notifications cache (NOTIF N-DATA): mirror server rows into the
/// shop Drift db (AppDatabase's `notifications` table, schema v14). The
/// writers are the sync transport (server fetch) and the realtime feed;
/// the cubit reads through the watches below — the live badge is a cache
/// watch, never a poll.
class NotificationsCache implements NotificationsCacheSink {
  final AppDatabase db;

  NotificationsCache(this.db);

  @override
  Future<void> upsert(NotificationEntity e) => db
      .into(db.notifications)
      .insertOnConflictUpdate(
        NotificationsCompanion.insert(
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

  /// Newest first — the list contract (the server page arrives in
  /// created_at desc order and the mirror preserves it).
  Stream<List<NotificationRow>> watchItems() =>
      (db.select(db.notifications)
            ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
          .watch();

  /// The live-badge counter: rows with no read receipt.
  Stream<int> watchUnreadCount() {
    final countExp = db.notifications.id.count();
    final query = db.notifications.selectOnly()
      ..addColumns([countExp])
      ..where(db.notifications.readAt.isNull());
    return query.watchSingle().map((r) => r.read(countExp) ?? 0);
  }

  /// The LOCAL half of the pessimistic read receipt: the RPC already
  /// succeeded, so stamp the rows now-ms (the next sync re-reads the
  /// server's own stamps). Only UNREAD rows flip — the unread count can
  /// only move down.
  Future<void> markReadLocal(
    Set<String> ids, {
    required int nowMs,
  }) async {
    if (ids.isEmpty) return;
    await (db.update(db.notifications)
          ..where((tbl) => tbl.id.isIn(ids) & tbl.readAt.isNull()))
        .write(NotificationsCompanion(readAt: Value(nowMs)));
  }

  /// Test/sign-out hygiene — wipe the mirror (the server is the truth).
  Future<void> clear() => db.delete(db.notifications).go();
}
