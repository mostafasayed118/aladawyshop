import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

OutboxService testService(
  SyncDb db, {
  String company = 'supplies',
  DateTime Function()? clock,
}) {
  return OutboxService(db: db, company: CompanyConfig(company), clock: clock);
}

Future<SyncOutboxData> enqueueQuote(
  OutboxService svc, [
  String entityId = 'q1',
]) {
  return svc.enqueue(
    entityType: 'quote',
    entityId: entityId,
    operation: SyncOperation.create,
    payloadJson: '{"id":"$entityId"}',
  );
}

void main() {
  late SyncDb db;
  late DateTime stubNow;
  late OutboxService svc;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    stubNow = DateTime(2026, 1, 1);
    svc = testService(db, clock: () => stubNow);
  });

  tearDown(() => db.close());

  void tick() => stubNow = stubNow.add(const Duration(seconds: 1));

  test(
    '1. enqueue creates a pending row with a unique key, stable across failure',
    () async {
      final row = await enqueueQuote(svc);

      expect(row.status, OutboxStatus.pending);
      expect(row.companyId, 'supplies');
      expect(row.retryCount, 0);
      expect(row.id, isNotEmpty);
      expect(row.idempotencyKey, isNotEmpty);
      expect(row.id, isNot(row.idempotencyKey));

      final other = await enqueueQuote(svc, 'q2');
      expect(other.idempotencyKey, isNot(row.idempotencyKey));

      final failed = await svc.markFailed(row.id, 'boom');
      expect(failed.idempotencyKey, row.idempotencyKey);
      expect(failed.retryCount, 1);
      expect(failed.lastError, 'boom');
    },
  );

  test('2. duplicate idempotency_key violates UNIQUE', () async {
    final row = await enqueueQuote(svc);
    final dup = SyncOutboxCompanion.insert(
      id: 'other-id',
      companyId: 'supplies',
      entityType: 'quote',
      entityId: 'qX',
      operation: SyncOperation.create,
      payloadJson: '{}',
      idempotencyKey: row.idempotencyKey,
      status: OutboxStatus.pending,
      createdAt: 1,
      updatedAt: 1,
    );
    await expectLater(
      db.into(db.syncOutbox).insert(dup),
      throwsA(predicate((e) => e.toString().contains('UNIQUE'))),
    );
  });

  test(
    '3. nextBatch: oldest-first, limited to N, sees failed, hides other companies',
    () async {
      final first = await enqueueQuote(svc, 'q1');
      tick();
      await enqueueQuote(svc, 'q2');
      tick();
      await enqueueQuote(svc, 'q3');
      tick();
      // Failed row sorts by its own (older) created_at.
      final failedRow = await enqueueQuote(svc, 'q4');
      for (var i = 0; i < OutboxService.maxAttempts; i++) {
        await svc.markFailed(failedRow.id, 'e$i');
      }
      // A row owned by another tenant in the same physical DB.
      final packSvc = testService(db, company: 'pack');
      await enqueueQuote(packSvc, 'pq1');
      // In-flight and done rows are not selectable.
      await svc.markSyncing([first.id]);
      final acked = await enqueueQuote(svc, 'q5');
      await svc.markAcked(acked.id);

      final batch = await svc.nextBatch(2);
      expect(batch.map((r) => r.entityId), ['q2', 'q3']);

      final all = await svc.nextBatch(10);
      expect(all.map((r) => r.entityId), ['q2', 'q3', 'q4']);
      expect(all.last.status, OutboxStatus.failed);
      expect(all.any((r) => r.companyId == 'pack'), isFalse);
    },
  );

  test('4. recoverSyncing: syncing -> pending, acked untouched', () async {
    final a = await enqueueQuote(svc, 'qa');
    final b = await enqueueQuote(svc, 'qb');
    await svc.markSyncing([a.id]);
    await svc.markAcked(b.id);

    final recovered = await svc.recoverSyncing();
    expect(recovered, 1);

    final rows = await svc.nextBatch(10);
    expect(rows.map((r) => r.entityId), ['qa']);
    expect((await svc.nextBatch(10)).single.status, OutboxStatus.pending);
  });

  test('5. sequential failures: retry_count climbs, failed at 10', () async {
    final row = await enqueueQuote(svc);

    for (var i = 1; i < OutboxService.maxAttempts; i++) {
      final r = await svc.markFailed(row.id, 'e$i');
      expect(r.retryCount, i);
      expect(r.status, OutboxStatus.pending);
    }
    final parked = await svc.markFailed(row.id, 'e10');
    expect(parked.retryCount, 10);
    expect(parked.status, OutboxStatus.failed);
    expect(parked.lastError, 'e10');
  });

  test(
    '6. composite transaction: write + enqueue fail together, no orphan',
    () async {
      await expectLater(
        db.transaction(() async {
          await enqueueQuote(svc);
          throw StateError('local write failed halfway');
        }),
        throwsStateError,
      );
      expect(await svc.nextBatch(10), isEmpty);
    },
  );

  test('7. sync_meta: set/get per scope', () async {
    expect(await svc.getLastPull('quotes:supplies'), isNull);

    await svc.setLastPull('quotes:supplies', 1000);
    await svc.setLastPull('qc:supplies', 2000);
    expect(await svc.getLastPull('quotes:supplies'), 1000);
    expect(await svc.getLastPull('qc:supplies'), 2000);

    await svc.setLastPull('quotes:supplies', 3000);
    expect(await svc.getLastPull('quotes:supplies'), 3000);
  });
}
