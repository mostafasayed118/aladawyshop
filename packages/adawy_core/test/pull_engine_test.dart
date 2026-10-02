import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_pull_transport.dart';

Map<String, dynamic> rec(String id, int ts) => {
  'server_id': id,
  'server_updated_at': ts,
  'name': id,
};

void main() {
  late SyncDb db;
  late OutboxService svc;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    svc = OutboxService(db: db, company: CompanyConfig('supplies'));
  });

  tearDown(() => db.close());

  test('pagination runs till an empty page, since advances per page', () async {
    final applied = <Map<String, dynamic>>[];
    // Documented server: honors `since` (window) + `limit` (head slice).
    final transport = FakePullTransport((scope, since, offset) {
      if (since == 0) return PullPage([rec('a', 10), rec('b', 20)]);
      if (since == 20) return PullPage([rec('c', 30)]);
      return const PullPage([]);
    });
    final engine = PullEngine(outbox: svc, transport: transport);

    final report = await engine.pullScope(
      scope: 'products:supplies',
      apply: (r) async => applied.addAll(r),
    );

    expect(report.pagesFetched, 3);
    expect(report.recordsApplied, 3);
    expect(report.cursor, 30);
    expect(applied.map((r) => r['server_id']), ['a', 'b', 'c']);
    expect(transport.calls.map((c) => c['since']), [
      0,
      20,
      30,
    ], reason: 'each page pulls since the last committed cursor');
    expect(await svc.getLastPull('products:supplies'), 30);
  });

  test('cursor resumes from stored value; per-scope isolation', () async {
    await svc.setLastPull('products:supplies', 100);
    final transport = FakePullTransport((scope, since, offset) {
      if (since == 100) return PullPage([rec('z', 150)]);
      return const PullPage([]);
    });
    final engine = PullEngine(outbox: svc, transport: transport);

    final report = await engine.pullScope(
      scope: 'products:supplies',
      apply: (_) async {},
    );

    expect(report.cursor, 150);
    expect(await svc.getLastPull('products:supplies'), 150);
    expect(await svc.getLastPull('quotes:supplies'), isNull);
  });

  test(
    'failed page throws without moving the cursor past the last commit',
    () async {
      var applied = 0;
      final transport = FakePullTransport(
        (scope, since, offset) => PullPage([rec('a', 10)]),
        failOnCall: 2,
      );
      final engine = PullEngine(outbox: svc, transport: transport);

      await expectLater(
        engine.pullScope(scope: 's', apply: (_) async => applied++),
        throwsA(isA<PullException>()),
      );
      expect(applied, 1);
      expect(await svc.getLastPull('s'), 10);
    },
  );

  test('apply failure rolls back its page (no apply, no cursor)', () async {
    final transport = FakePullTransport(
      (scope, since, offset) => PullPage([rec('a', 10)]),
    );
    final engine = PullEngine(outbox: svc, transport: transport);

    await expectLater(
      engine.pullScope(
        scope: 's',
        apply: (records) async {
          await svc.setLastPull('s', 999); // would commit if not rolled back
          throw StateError('domain write failed');
        },
      ),
      throwsStateError,
    );
    expect(await svc.getLastPull('s'), isNull);
  });

  test(
    'hasPendingOutbox flags unacked rows, ignores acked + other tenants',
    () async {
      final row = await svc.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      expect(
        await svc.hasPendingOutbox(entityType: 'quote', entityId: 'q1'),
        isTrue,
      );
      expect(
        await svc.hasPendingOutbox(entityType: 'quote', entityId: 'nope'),
        isFalse,
      );

      await svc.markAcked(row.id);
      expect(
        await svc.hasPendingOutbox(entityType: 'quote', entityId: 'q1'),
        isFalse,
      );

      final packSvc = OutboxService(db: db, company: CompanyConfig('pack'));
      await packSvc.enqueue(
        entityType: 'quote',
        entityId: 'pq1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      expect(
        await svc.hasPendingOutbox(entityType: 'quote', entityId: 'pq1'),
        isFalse,
      );
    },
  );
}
