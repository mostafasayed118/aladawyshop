import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_notifications/adawy_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shared admin inbox (dedup of the pack/print NOTIF 2B-2 / 2B-3 clone):
/// cubit lifecycle, signed-out classification, the derived unread count and
/// the PESSIMISTIC mark-read receipt.
void main() {
  AdawyNotification row(String id, {DateTime? readAt, String? type}) =>
      AdawyNotification(
        id: id,
        type: type ?? 'pack_quote_submitted',
        payload: const {'ref': 'PK-2026-0001', 'customer': 'Sara'},
        readAt: readAt,
        createdAt: DateTime(2026, 11, 6, 10),
      );

  test('load: loading -> ready, unreadCount derived from read_at', () async {
    final repo = _FakeSource(
      rows: [
        row('n1'),
        row('n2', readAt: DateTime(2026)),
      ],
    );
    final cubit = AdminNotificationsCubit(
      repository: repo,
      isUnauthorized: (_) => false,
    );
    final states = <AdminNotificationsStatus>[];
    final sub = cubit.stream.listen((s) => states.add(s.status));

    await cubit.load();
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(states, [
      AdminNotificationsStatus.loading,
      AdminNotificationsStatus.ready,
    ]);
    expect(cubit.state.rows.length, 2);
    expect(cubit.state.unreadCount, 1);
    expect(cubit.state.signedOut, isFalse);
    await cubit.close();
  });

  test('load: unauthorized -> ready + signedOut (never failure)', () async {
    final repo = _FakeSource(throwOnFetch: const _Unauthorized());
    final cubit = AdminNotificationsCubit(
      repository: repo,
      isUnauthorized: (e) => e is _Unauthorized,
    );
    await cubit.load();
    expect(cubit.state.status, AdminNotificationsStatus.ready);
    expect(cubit.state.signedOut, isTrue);
    expect(cubit.state.rows, isEmpty);
    await cubit.close();
  });

  test('load: generic failure keeps the last rows and flags failure', () async {
    final repo = _FakeSource(rows: [row('n1')]);
    final cubit = AdminNotificationsCubit(
      repository: repo,
      isUnauthorized: (_) => false,
    );
    await cubit.load();
    expect(cubit.state.rows.length, 1);

    repo.throwOnFetch = StateError('offline');
    await cubit.refresh();
    expect(cubit.state.status, AdminNotificationsStatus.failure);
    expect(cubit.state.rows.length, 1, reason: 'cache-keeps-rows posture');
    await cubit.close();
  });

  test('markRead: optimistic flags only AFTER the RPC succeeds', () async {
    final repo = _FakeSource(rows: [row('n1'), row('n2')]);
    final cubit = AdminNotificationsCubit(
      repository: repo,
      isUnauthorized: (_) => false,
    );
    await cubit.load();

    // Failure: rows stay unread.
    repo.markReadResult = false;
    await cubit.markRead(['n1']);
    expect(cubit.state.unreadCount, 2);

    // Success: only the requested row flips.
    repo.markReadResult = true;
    await cubit.markRead(['n1']);
    expect(repo.markedIds, ['n1']);
    expect(cubit.state.rows.firstWhere((r) => r.id == 'n1').readAt, isNotNull);
    expect(cubit.state.rows.firstWhere((r) => r.id == 'n2').readAt, isNull);
    await cubit.close();
  });

  test('markRead: empty ids is a no-op (no RPC)', () async {
    final repo = _FakeSource(rows: [row('n1')]);
    final cubit = AdminNotificationsCubit(
      repository: repo,
      isUnauthorized: (_) => false,
    );
    await cubit.markRead(const []);
    expect(repo.markReadCalls, 0);
    await cubit.close();
  });
}

class _Unauthorized implements Exception {
  const _Unauthorized();
}

class _FakeSource implements AdminNotificationsSource {
  List<AdawyNotification> rows;
  Object? throwOnFetch;
  bool markReadResult = true;
  int markReadCalls = 0;
  List<String> markedIds = const [];

  _FakeSource({this.rows = const [], this.throwOnFetch});

  @override
  Future<List<AdawyNotification>> fetch() async {
    final err = throwOnFetch;
    if (err != null) throw err;
    return rows;
  }

  @override
  Future<bool> markRead(List<String> ids) async {
    markReadCalls++;
    markedIds = ids;
    return markReadResult;
  }
}
