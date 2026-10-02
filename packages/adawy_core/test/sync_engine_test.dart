import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_sync_transport.dart';

void main() {
  late SyncDb db;
  late DateTime stubNow;
  late OutboxService svc;
  late FakeSyncTransport transport;
  late SyncEngine engine;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    stubNow = DateTime(2026, 1, 1);
    svc = OutboxService(
      db: db,
      company: CompanyConfig('supplies'),
      clock: () => stubNow,
    );
    transport = FakeSyncTransport();
    engine = SyncEngine(
      outbox: svc,
      transport: transport,
      clock: () => stubNow,
    );
  });

  tearDown(() => db.close());

  Future<SyncOutboxData> enqueue(String entityId) => svc.enqueue(
    entityType: 'quote',
    entityId: entityId,
    operation: SyncOperation.create,
    payloadJson: '{"id":"$entityId"}',
  );

  Future<SyncOutboxData> rowOf(String id) =>
      (db.select(db.syncOutbox)..where((t) => t.id.equals(id))).getSingle();

  test(
    '1. full success path: pending -> syncing -> acked + server data in report',
    () async {
      final a = await enqueue('qa');
      final b = await enqueue('qb');
      transport.script[a.id] = const PushSuccess(
        serverId: 'srv-a',
        serverUpdatedAt: 100,
      );
      transport.script[b.id] = const PushSuccess(
        serverId: 'srv-b',
        serverUpdatedAt: 200,
      );

      final report = await engine.runPush();

      expect(report.attempted, 2);
      expect(report.failed, 0);
      expect(report.acked.map((e) => e.outboxId), [a.id, b.id]);
      expect(report.acked.first.serverId, 'srv-a');
      expect(report.acked.first.serverUpdatedAt, 100);
      expect((await rowOf(a.id)).status, OutboxStatus.acked);
      expect((await rowOf(b.id)).status, OutboxStatus.acked);
    },
  );

  test(
    '2. 5xx: back to pending + retry_count + last_error; skipped before 2s, picked after',
    () async {
      final a = await enqueue('qa');
      transport.script[a.id] = const PushFailure(
        message: 'HTTP 500',
        retryable: true,
      );

      final first = await engine.runPush();
      expect(first.failed, 1);
      expect(first.acked, isEmpty);
      var row = await rowOf(a.id);
      expect(row.status, OutboxStatus.pending);
      expect(row.retryCount, 1);
      expect(row.lastError, 'HTTP 500');

      // Same trigger instant: backoff (2s) not elapsed — no new transport call.
      await engine.runPush();
      expect(transport.calls.length, 1);

      // After the backoff the row is eligible again.
      stubNow = stubNow.add(const Duration(seconds: 3));
      transport.script[a.id] = const PushSuccess(
        serverId: 'srv-a',
        serverUpdatedAt: 5,
      );
      final third = await engine.runPush();
      expect(transport.calls.length, 2);
      expect(third.acked.single.serverId, 'srv-a');
      expect((await rowOf(a.id)).status, OutboxStatus.acked);
    },
  );

  test('3. 400: failed immediately, retry_count untouched', () async {
    final a = await enqueue('qa');
    transport.script[a.id] = const PushFailure(
      message: 'HTTP 400',
      retryable: false,
    );

    final report = await engine.runPush();
    expect(report.failed, 1);

    final row = await rowOf(a.id);
    expect(row.status, OutboxStatus.failed);
    expect(row.retryCount, 0);
    expect(row.lastError, 'HTTP 400');

    // Terminal: later triggers never select it.
    await engine.runPush();
    expect(transport.calls.length, 1);
  });

  test(
    '4. a failed row mid-batch stops nothing; sends go one by one in order',
    () async {
      final a = await enqueue('qa');
      final b = await enqueue('qb');
      final c = await enqueue('qc');
      transport.script[a.id] = const PushSuccess(
        serverId: 'srv-a',
        serverUpdatedAt: 1,
      );
      transport.script[b.id] = const PushFailure(
        message: 'HTTP 503',
        retryable: true,
      );
      transport.script[c.id] = const PushSuccess(
        serverId: 'srv-c',
        serverUpdatedAt: 3,
      );

      final report = await engine.runPush();

      expect(transport.calls.map((r) => r.id), [a.id, b.id, c.id]);
      expect(report.attempted, 3);
      expect(report.failed, 1);
      expect(report.acked.map((e) => e.outboxId), [a.id, c.id]);
      expect((await rowOf(a.id)).status, OutboxStatus.acked);
      expect((await rowOf(b.id)).status, OutboxStatus.pending);
      expect((await rowOf(c.id)).status, OutboxStatus.acked);
    },
  );

  test('5. manualRetry reopens a failed row, key unchanged', () async {
    final a = await enqueue('qa');
    transport.script[a.id] = const PushFailure(
      message: 'HTTP 400',
      retryable: false,
    );
    await engine.runPush();
    expect((await rowOf(a.id)).status, OutboxStatus.failed);

    await engine.manualRetry(a.id);
    var row = await rowOf(a.id);
    expect(row.status, OutboxStatus.pending);
    expect(row.retryCount, 0);
    expect(row.idempotencyKey, a.idempotencyKey);

    // Double-tap on a non-failed row is a safe no-op.
    await engine.manualRetry(a.id);
    row = await rowOf(a.id);
    expect(row.status, OutboxStatus.pending);

    transport.script[a.id] = const PushSuccess(
      serverId: 'srv-a',
      serverUpdatedAt: 9,
    );
    final report = await engine.runPush();
    expect(report.acked.single.outboxId, a.id);
  });

  test(
    '6. isolation: pack rows and syncing rows never reach the transport',
    () async {
      final packSvc = OutboxService(
        db: db,
        company: CompanyConfig('pack'),
        clock: () => stubNow,
      );
      await packSvc.enqueue(
        entityType: 'quote',
        entityId: 'pq1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      final stuck = await enqueue('stuck');
      await svc.markSyncing([stuck.id]);
      await enqueue('mine');

      await engine.runPush();

      expect(transport.calls.any((r) => r.companyId == 'pack'), isFalse);
      expect(transport.calls.any((r) => r.id == stuck.id), isFalse);
      expect((await rowOf(stuck.id)).status, OutboxStatus.syncing);
    },
  );

  test('7. empty batch = no transport calls', () async {
    final report = await engine.runPush();
    expect(report.attempted, 0);
    expect(report.failed, 0);
    expect(report.acked, isEmpty);
    expect(transport.calls, isEmpty);
  });
}
