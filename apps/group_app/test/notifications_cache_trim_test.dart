import 'package:adawy_core/adawy_core.dart' show NotificationEntity;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/notifications/data/notifications_cache.dart';

void main() {
  late ChatDatabase db;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  NotificationsCache cache() => NotificationsCache(db);

  NotificationEntity row(String id, {int? readAt, required int createdAt}) =>
      NotificationEntity(
        id: id,
        companyId: 'group',
        userId: 'uid-1',
        type: 'chat_message',
        payloadJson: '{}',
        readAt: readAt,
        createdAt: createdAt,
      );

  test(
    'trimTo keeps the newest N read rows and preserves older unread rows',
    () async {
      final c = cache();
      final rows = <NotificationEntity>[
        for (var i = 0; i < 210; i++)
          row('r$i', createdAt: 1000 + i, readAt: 9999),
        for (var i = 0; i < 10; i++) row('u$i', createdAt: 500 + i),
      ];
      await c.upsertAll(rows);
      await c.trimTo(NotificationsCache.keepRecent);

      final items = await c.watchItems().first;
      final unread = await c.watchUnreadCount().first;
      final read = items.where((r) => r.id.startsWith('r'));
      expect(read, hasLength(200));
      expect(read.every((r) => r.createdAt >= 1010), isTrue);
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
    await c.trimTo(NotificationsCache.keepRecent);
    expect(await c.watchItems().first, hasLength(2));
  });
}
