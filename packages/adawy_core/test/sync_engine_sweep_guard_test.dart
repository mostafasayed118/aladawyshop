import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_batch_transport.dart';

void main() {
  late SyncDb db;
  late DateTime stubNow;
  late OutboxService svc;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    stubNow = DateTime(2026, 1, 1);
    svc = OutboxService(
      db: db,
      company: CompanyConfig('supplies'),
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
    'C-AUD-4: a throwing pushBatch never strands rows in syncing  they '
    'are parked per the retry semantics and the exception propagates',
    () async {
      final a = await enqueue('qa');
      final b = await enqueue('qb');
      final transport = FakeBatchTransport(
        handler: (rows) => throw StateError('contract violation'),
      );
      final engine = SyncEngine(
        outbox: svc,
        transport: transport,
        clock: () => stubNow,
      );

      await expectLater(engine.runPush(), throwsStateError);

      for (final id in [a.id, b.id]) {
        final row = await rowOf(id);
        expect(row.status, isNot(OutboxStatus.syncing));
        expect(row.status, OutboxStatus.pending);
        expect(row.retryCount, 1);
        expect(row.lastError, 'push_sweep_failed');
      }

      // Visible again: after the backoff the next trigger re-selects them.
      stubNow = stubNow.add(const Duration(seconds: 3));
      transport.handler = null; // healthy echo server
      final report = await engine.runPush();
      expect(report.acked.map((e) => e.outboxId), [a.id, b.id]);
    },
  );
}
