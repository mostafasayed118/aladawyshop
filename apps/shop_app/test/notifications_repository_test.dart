import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/data/notifications_cache.dart';
import 'package:shop_app/features/notifications/data/notifications_repository.dart';

/// NOTIF N-DATA repository gates: the server→cache sync mirrors rows
/// (newest first, unread counting), failures are SILENT no-ops (the cache
/// keeps its rows; the next refresh retries), and the read receipt is
/// PESSIMISTIC  the RPC runs first, the local stamp lands only on success.
void main() {
  late AppDatabase db;
  late FakeNotificationsTransport transport;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    transport = FakeNotificationsTransport();
  });

  tearDown(() async {
    await db.close();
  });

  NotificationsRepository repo({
    Future<String?> Function()? resolveToken,
    Future<String?> Function()? resolveUid,
  }) => NotificationsRepository(
    transport: transport,
    cache: NotificationsCache(db),
    resolveToken: resolveToken ?? (() async => 'jwt-token'),
    resolveUid: resolveUid ?? (() async => 'uid-1'),
  );

  Map<String, dynamic> serverRow(
    String id, {
    int? readAt,
    int createdAt = 1000,
    Object? payload,
  }) => serverRowForTest(
    id,
    readAt: readAt,
    createdAt: createdAt,
    payload: payload,
  );

  test(
    'syncFromServer mirrors rows; items order newest-first; unread counts',
    () async {
      final cache = NotificationsCache(db);
      transport.rows = [
        serverRow('n1', createdAt: 3000),
        serverRow('n2', createdAt: 1000),
        serverRow('n3', createdAt: 2000, readAt: 2500),
      ];
      await repo().syncFromServer();

      expect(transport.fetchCalls, 1);
      expect(transport.lastFetchUserId, 'uid-1'); // client filter re-asserted
      final items = await cache.watchItems().first;
      expect(items.map((r) => r.id), ['n1', 'n3', 'n2']); // created_at DESC
      final unread = await cache.watchUnreadCount().first;
      expect(unread, 2); // n3 arrived read
      // payload jsonb-as-text: an object payload lands as its JSON encoding.
      expect(items.first.payload, '{"quote_id":"q1","ref":"Q-1","total":242}');
      expect(items.first.companyId, 'supplies');
    },
  );

  test(
    'syncFromServer is a silent no-op without a token (zero fetch calls)',
    () async {
      transport.rows = [serverRow('n1')];
      await repo(resolveToken: () async => null).syncFromServer();
      expect(transport.fetchCalls, 0);
      expect(await db.select(db.notifications).get(), isEmpty);
    },
  );

  test(
    'syncFromServer swallows transport failures  cache keeps its rows',
    () async {
      final cache = NotificationsCache(db);
      transport.rows = [serverRow('n1')];
      final r = repo();
      await r.syncFromServer();
      expect(transport.fetchCalls, 1);

      transport.fetchError = const NotificationsTransportException('HTTP 500');
      transport.rows = [serverRow('n1'), serverRow('n2', createdAt: 2000)];
      await r.syncFromServer(); // must NOT throw
      final items = await cache.watchItems().first;
      expect(items.map((e) => e.id), ['n1']); // stale page kept, nothing wiped
    },
  );

  test(
    'markRead: RPC first, then the local stamp; unread-only flips',
    () async {
      final cache = NotificationsCache(db);
      transport.rows = [
        serverRow('n1', createdAt: 2000),
        serverRow('n2', createdAt: 1000, readAt: 1500),
      ];
      final r = repo();
      await r.syncFromServer();

      final ok = await r.markRead(['n1', 'n2']);
      expect(ok, isTrue);
      expect(transport.markReadCalls, 1);
      expect(transport.lastMarkReadIds, ['n1', 'n2']);
      final unread = await cache.watchUnreadCount().first;
      expect(unread, 0);
      // n2 was already read  its receipt is untouched (unread-only update).
      final rows = await db.select(db.notifications).get();
      expect(rows.firstWhere((e) => e.id == 'n2').readAt, 1500);
      expect(rows.firstWhere((e) => e.id == 'n1').readAt, isNotNull);
    },
  );

  test(
    'markRead is pessimistic: RPC failure leaves rows unread, returns false',
    () async {
      final cache = NotificationsCache(db);
      transport.rows = [serverRow('n1', createdAt: 2000)];
      final r = repo();
      await r.syncFromServer();

      transport.markReadError = const NotificationsTransportException(
        'HTTP 401',
      );
      final ok = await r.markRead(['n1']); // must NOT throw
      expect(ok, isFalse);
      final unread = await cache.watchUnreadCount().first;
      expect(unread, 1); // nothing stamped
    },
  );
}

class FakeNotificationsTransport implements NotificationsTransport {
  List<Map<String, dynamic>> rows = const [];
  Object? fetchError;
  Object? markReadError;
  int fetchCalls = 0;
  int markReadCalls = 0;
  List<String>? lastMarkReadIds;
  String? lastFetchUserId;

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String token,
    String? userId,
  }) async {
    fetchCalls++;
    lastFetchUserId = userId;
    final err = fetchError;
    if (err != null) throw err;
    return rows;
  }

  @override
  Future<int> markRead({
    required List<String> ids,
    required String token,
  }) async {
    markReadCalls++;
    lastMarkReadIds = ids;
    final err = markReadError;
    if (err != null) throw err;
    return 2;
  }
}

/// Shared server-row builder (snake_case PostgREST shape)  also imported by
/// notifications_cubit_test.dart so both suites parse the SAME wire shape.
Map<String, dynamic> serverRowForTest(
  String id, {
  int? readAt,
  int createdAt = 1000,
  Object? payload,
}) => {
  'id': id,
  'company_id': 'supplies',
  'user_id': 'uid-1',
  'type': 'quote_submitted',
  'payload': payload ?? {'quote_id': 'q1', 'ref': 'Q-1', 'total': 242},
  'read_at': readAt,
  'created_at': createdAt,
};
