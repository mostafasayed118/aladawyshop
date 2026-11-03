import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/data/notifications_cache.dart';
import 'package:shop_app/features/notifications/data/notifications_realtime_service.dart';
import 'package:shop_app/features/notifications/data/notifications_repository.dart';
import 'package:shop_app/features/notifications/data/realtime/notifications_realtime_socket.dart';
import 'package:shop_app/features/notifications/presentation/cubit/notifications_cubit.dart';

import 'notifications_repository_test.dart'
    show FakeNotificationsTransport, serverRowForTest;

/// NOTIF N-DATA cubit gates: load() reaches ready with cache-driven items +
/// unread count, the realtime feed's INSERT/UPDATE rows tick the state LIVE
/// (badge without polling), markRead is pessimistic (RPC first, silent
/// failure), and close() tears the feed down.
void main() {
  late AppDatabase db;
  late FakeNotificationsTransport transport;
  late FakeRealtimeSocket socket;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    transport = FakeNotificationsTransport();
    socket = FakeRealtimeSocket();
  });

  tearDown(() async {
    await db.close();
  });

  // HYGIENE-F2 (same rule as cart_draft_test): fixed waits race async cache
  // watches  poll until the probe is satisfied, deadline-bounded.
  Future<T> pollFor<T>(
    Future<T> Function() probe,
    bool Function(T) done, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final deadline = DateTime.now().add(timeout);
    var value = await probe();
    while (!done(value) && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      value = await probe();
    }
    return value;
  }

  NotificationsCubit cubit() => NotificationsCubit(
    repository: NotificationsRepository(
      transport: transport,
      cache: NotificationsCache(db),
      resolveToken: () async => 'jwt-token',
      resolveUid: () async => 'uid-1',
    ),
    realtime: NotificationsRealtimeService(
      socket: socket,
      cache: NotificationsCache(db),
    ),
    resolveUid: () async => 'uid-1',
    resolveToken: () async => 'jwt-token',
  );

  test(
    'load(): status ready, items + unreadCount from the server page, realtime started',
    () async {
      transport.rows = [
        serverRowForTest('n1', createdAt: 2000),
        serverRowForTest('n2', createdAt: 1000, readAt: 1500),
      ];
      final c = cubit();
      await c.load();

      final s = await pollFor(
        () async => c.state,
        (s) => s.status == NotificationsStatus.ready && s.items.length == 2,
      );
      expect(s.status, NotificationsStatus.ready);
      expect(s.items.map((r) => r.id), ['n1', 'n2']);
      expect(s.unreadCount, 1);
      // The feed subscribed THIS user with the member JWT published.
      expect(socket.subscribeCalls, 1);
      expect(socket.lastUserId, 'uid-1');
      expect(socket.authToken, 'jwt-token');
      await c.close();
    },
  );

  test('load() is idempotent per user  no duplicate subscription', () async {
    final c = cubit();
    await c.load();
    await c.load();
    expect(socket.subscribeCalls, 1);
    await c.close();
  });

  test(
    'LIVE badge: a realtime INSERT ticks items + unreadCount without polling',
    () async {
      transport.rows = const [];
      final c = cubit();
      await c.load();
      expect(c.state.items, isEmpty);

      final onChange = socket.onChange;
      expect(onChange, isNotNull);
      onChange!(serverRowForTest('n-live', createdAt: 5000));

      final s = await pollFor(
        () async => c.state,
        (s) => s.items.any((r) => r.id == 'n-live'),
      );
      expect(s.unreadCount, 1);
      expect(s.items.single.id, 'n-live');
      await c.close();
    },
  );

  test(
    'LIVE badge: a realtime UPDATE (cross-device read receipt) drops the unread count',
    () async {
      transport.rows = [serverRowForTest('n1', createdAt: 2000)];
      final c = cubit();
      await c.load();
      await pollFor(() async => c.state, (s) => s.unreadCount == 1);

      socket.onChange!(serverRowForTest('n1', createdAt: 2000, readAt: 9999));
      final s = await pollFor(() async => c.state, (s) => s.unreadCount == 0);
      expect(s.items.single.readAt, 9999);
      await c.close();
    },
  );

  test(
    'markRead: RPC success flips the badge; RPC failure leaves it (silent)',
    () async {
      transport.rows = [
        serverRowForTest('n1', createdAt: 2000),
        serverRowForTest('n2', createdAt: 1000),
      ];
      final c = cubit();
      await c.load();
      await pollFor(() async => c.state, (s) => s.unreadCount == 2);

      await c.markRead(['n1']);
      var s = await pollFor(() async => c.state, (s) => s.unreadCount == 1);
      expect(transport.markReadCalls, 1);

      transport.markReadError = const NotificationsTransportException(
        'HTTP 500',
      );
      await c.markRead(['n2']); // must NOT throw
      s = await pollFor(() async => c.state, (s) => s.unreadCount == 1);
      expect(s.unreadCount, 1); // pessimistic: nothing stamped
      await c.close();
    },
  );

  test(
    'signed-out / demo gate: load() still reaches ready, realtime never starts',
    () async {
      transport.rows = const [];
      final c = NotificationsCubit(
        repository: NotificationsRepository(
          transport: transport,
          cache: NotificationsCache(db),
          resolveToken: () async => null,
          resolveUid: () async => null,
        ),
        realtime: NotificationsRealtimeService(
          socket: socket,
          cache: NotificationsCache(db),
        ),
        resolveUid: () async => null,
        resolveToken: () async => null,
      );
      await c.load();
      final s = await pollFor(
        () async => c.state,
        (s) => s.status == NotificationsStatus.ready,
      );
      expect(s.items, isEmpty);
      expect(socket.subscribeCalls, 0); // no uid/token → fetch-driven only
      await c.close();
    },
  );

  test(
    'close() tears the feed down (subscription cancelled, socket unauthed)',
    () async {
      transport.rows = const [];
      final c = cubit();
      await c.load();
      expect(socket.cancels, 0);
      await c.close();
      expect(socket.cancels, 1);
      expect(socket.authToken, isNull); // setAuth(null) ran
    },
  );
}

/// Records the subscription seam without a live realtime server.
class FakeRealtimeSocket implements NotificationsRealtimeSocket {
  String? authToken;
  int subscribeCalls = 0;
  int cancels = 0;
  String? lastUserId;
  void Function(Map<String, dynamic> newRow)? onChange;

  @override
  Future<void> setAuth(String? token) async {
    authToken = token;
  }

  @override
  NotificationsRealtimeSubscription subscribeUserNotifications({
    required String userId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribeCalls++;
    lastUserId = userId;
    this.onChange = onChange;
    return _FakeSubscription(() => cancels++);
  }

  @override
  Future<void> close() async {}
}

class _FakeSubscription implements NotificationsRealtimeSubscription {
  final void Function() onCancel;

  _FakeSubscription(this.onCancel);

  @override
  Future<void> cancel() async => onCancel();
}
