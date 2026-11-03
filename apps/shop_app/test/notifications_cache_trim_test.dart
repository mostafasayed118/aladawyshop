import 'package:adawy_core/adawy_core.dart' show NotificationEntity;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/data/notifications_cache.dart';

/// NOTIF N-FIX-10/11/12 cache gates: the sync mirror writes in ONE batch
/// (final state = upsert semantics), the cache bounds itself to the newest
/// fetch page (unread rows preserved), and same-ms rows keep a STABLE
/// id-desc order between emissions.
void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  NotificationsCache cache() => NotificationsCache(db);

  NotificationEntity row(
    String id, {
    int? readAt,
    required int createdAt,
    String payloadJson = '{}',
  }) => NotificationEntity(
    id: id,
    companyId: 'supplies',
    userId: 'uid-1',
    type: 'quote_submitted',
    payloadJson: payloadJson,
    readAt: readAt,
    createdAt: createdAt,
  );

  test(
    'upsertAll re-writes the same row in place (batch = upsert semantics)',
    () async {
      final c = cache();
      await c.upsertAll([row('n1', createdAt: 1000, payloadJson: '{"v":1}')]);
      await c.upsertAll([row('n1', createdAt: 1000, payloadJson: '{"v":2}')]);

      final items = await c.watchItems().first;
      expect(items, hasLength(1));
      expect(items.single.payload, '{"v":2}');
    },
  );

  test(
    'trimTo keeps the newest N read rows and preserves older unread rows',
    () async {
      final c = cache();
      final rows = <NotificationEntity>[
        // 210 read rows, stamps 1000..1209.
        for (var i = 0; i < 210; i++)
          row('r$i', createdAt: 1000 + i, readAt: 9999),
        // 10 UNREAD rows older than any read row — must survive the trim.
        for (var i = 0; i < 10; i++) row('u$i', createdAt: 500 + i),
      ];
      await c.upsertAll(rows);
      await c.trimTo(NotificationsCache.keepRecent);

      final items = await c.watchItems().first;
      final unread = await c.watchUnreadCount().first;
      // The 10 oldest READ rows are gone; every unread row survives.
      expect(items.where((r) => r.id.startsWith('r')), hasLength(200));
      expect(
        items.every((r) => !r.id.startsWith('r') || r.createdAt >= 1010),
        isTrue,
      );
      expect(unread, 10);
      expect(items.where((r) => r.id.startsWith('u')), hasLength(10));
    },
  );

  test('trimTo under the bound is a no-op', () async {
    final c = cache();
    await c.upsertAll([
      row('n1', createdAt: 1000),
      row('n2', createdAt: 2000, readAt: 5),
    ]);
    await c.trimTo(200);
    final items = await c.watchItems().first;
    expect(items, hasLength(2));
  });

  test(
    'watchItems tiebreak: same-ms rows keep a stable id-desc order',
    () async {
      final c = cache();
      await c.upsertAll([
        row('aaa', createdAt: 1000),
        row('zzz', createdAt: 1000),
        row('mmm', createdAt: 1000),
      ]);

      final first = await c.watchItems().first;
      expect(first.map((r) => r.id), ['zzz', 'mmm', 'aaa']);
      final second = await c.watchItems().first;
      expect(second.map((r) => r.id), ['zzz', 'mmm', 'aaa']); // stable
    },
  );
}
