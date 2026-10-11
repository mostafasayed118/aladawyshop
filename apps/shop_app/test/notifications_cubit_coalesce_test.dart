import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/data/notifications_cache.dart';
import 'package:shop_app/features/notifications/data/notifications_realtime_service.dart';
import 'package:shop_app/features/notifications/data/notifications_repository.dart';
import 'package:shop_app/features/notifications/presentation/cubit/notifications_cubit.dart';

import 'notifications_test_support.dart'
    show FakeNotificationsTransport, FakeRealtimeSocket, serverRowForTest;

/// NOTIF N-FIX-14 gate: the two cache watches (items + unread count) fire
/// together on every cache write — the cubit must emit ONE state per write,
/// not two (double rebuilds on the bell + the center).
void main() {
  test('a realtime cache write produces exactly ONE emission', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final transport = FakeNotificationsTransport()..rows = const [];
    final socket = FakeRealtimeSocket();
    final cache = NotificationsCache(db);
    final cubit = NotificationsCubit(
      repository: NotificationsRepository(
        transport: transport,
        cache: cache,
        resolveToken: () async => 'jwt-token',
        resolveUid: () async => 'uid-1',
      ),
      realtime: NotificationsRealtimeService(socket: socket, cache: cache),
      resolveUid: () async => 'uid-1',
      resolveToken: () async => 'jwt-token',
    );
    addTearDown(() async {
      await cubit.close();
      await db.close();
    });

    final emissions = <NotificationsState>[];
    final sub = cubit.stream.listen(emissions.add);
    await cubit.load();
    // Settle: the watch priming + the load's loading/ready emits flush.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final baseline = emissions.length;

    // ONE cache write (the realtime mirror) — the coalesced emission.
    socket.onChange!(serverRowForTest('n-live', createdAt: 5000));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(cubit.state.items.single.id, 'n-live');
    expect(cubit.state.unreadCount, 1);
    expect(emissions.length - baseline, 1);
    await sub.cancel();
  });
}
