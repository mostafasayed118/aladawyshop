import 'package:adawy_core/adawy_core.dart' show NotificationsCacheSink;
import 'package:drift/drift.dart';

import '../../../data/database/app_database.dart';
import 'notifications_models.dart';

/// Local notifications cache (NOTIF N-DATA): mirror server rows into the
/// shop Drift db (AppDatabase's `notifications` table, schema v14). The
/// writers are the sync transport (server fetch) and the realtime feed;
/// the cubit reads through the watches below  the live badge is a cache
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

  Future<void> upsertAll(Iterable<NotificationEntity> rows) {
    final companions = [
      for (final e in rows)
        NotificationsCompanion.insert(
          id: e.id,
          companyId: Value(e.companyId),
          userId: e.userId,
          type: e.type,
          payload: Value(e.payloadJson),
          readAt: Value(e.readAt),
          createdAt: e.createdAt,
        ),
    ];
    if (companions.isEmpty) return Future.value();
    // N-FIX-10: ONE batch (was up to fetchLimit sequential awaited inserts
    // per sync); final table state identical to the per-row upsert.
    return db.batch((b) {
      for (final c in companions) {
        b.insert(db.notifications, c, onConflict: DoUpdate((_) => c));
      }
    });
  }

  /// The server page size (adawy_core fetchLimit) — the cache bound rides
  /// it so the mirror can never outgrow what a fresh sync would restore.
  static const keepRecent = 200;

  /// N-FIX-11: bound the mirror to the newest [n] rows — delete rows older
  /// than the newest-N stamp, PRESERVING unread rows (a not-yet-read
  /// notification must never vanish because newer traffic pushed it out).
  /// Called after each successful sync (the repository's post-upsert step).
  Future<void> trimTo(int n) async {
    if (n <= 0) return;
    final newestN =
        db.select(db.notifications)
          ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])
          ..limit(n);
    final kept = await newestN.get();
    if (kept.length < n) return; // under the bound — nothing to trim
    final cutoff = kept.last.createdAt;
    await (db.delete(db.notifications)
          ..where(
            (tbl) =>
                tbl.createdAt.isSmallerThanValue(cutoff) &
                tbl.readAt.isNotNull(),
          ))
        .go();
  }

  /// Newest first  the list contract (the server page arrives in
  /// created_at desc order and the mirror preserves it). N-FIX-12: the id
  /// desc tiebreak — same-ms batch rows used to shuffle between emissions.
  Stream<List<NotificationRow>> watchItems() =>
      (db.select(db.notifications)
            ..orderBy([
              (tbl) => OrderingTerm.desc(tbl.createdAt),
              (tbl) => OrderingTerm.desc(tbl.id),
            ]))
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
  /// server's own stamps). Only UNREAD rows flip  the unread count can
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

  /// Test/sign-out hygiene  wipe the mirror (the server is the truth).
  Future<void> clear() => db.delete(db.notifications).go();
}
