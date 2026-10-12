import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_batch_transport.dart';

/// TASK 28  batch client state machine (TASK 27 §8 list), on the fake.
/// Per-row autonomy, HTTP-200-with-per-row-verdicts, correlation by
/// `idempotency_key` NEVER by index. Legacy single-row path: sync_engine_test
/// + dio_sync_transport_test (untouched, still green through the default
/// `pushBatch` fallback).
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

  Future<SyncOutboxData> enqueue(String entityId, [String? payloadJson]) =>
      svc.enqueue(
        entityType: 'quote',
        entityId: entityId,
        operation: SyncOperation.create,
        payloadJson: payloadJson ?? '{"id":"$entityId"}',
      );

  Future<SyncOutboxData> rowOf(String id) =>
      (db.select(db.syncOutbox)..where((t) => t.id.equals(id))).getSingle();

  SyncEngine engineWith(FakeBatchTransport transport) =>
      SyncEngine(outbox: svc, transport: transport, clock: () => stubNow);

  test(
    '1. happy 20-row batch: one call, all acked with per-row server ids',
    () async {
      final rows = [for (var i = 0; i < 20; i++) await enqueue('q$i')];
      final transport = FakeBatchTransport();
      final report = await engineWith(transport).runPush();

      expect(transport.batchCalls.length, 1);
      expect(transport.batchCalls.single.length, 20);
      expect(report.attempted, 20);
      expect(report.failed, 0);
      final byOutbox = {for (final a in report.acked) a.outboxId: a};
      for (final r in rows) {
        expect(byOutbox[r.id]!.serverId, 'srv-${r.entityId}');
        expect(byOutbox[r.id]!.serverUpdatedAt, 42);
        expect((await rowOf(r.id)).status, OutboxStatus.acked);
      }
    },
  );

  test(
    '2. mixed outcome: row #7 invalid_lines  only #7 final-parked, 19 acked',
    () async {
      final rows = [for (var i = 0; i < 20; i++) await enqueue('q$i')];
      final badRow = rows[6]; // the 7th row, oldest-first order
      final transport = FakeBatchTransport(
        handler: (chunk) async {
          return BatchPushOutcome.ok([
            for (var i = 0; i < chunk.length; i++)
              i == 6
                  ? BatchRowOutcome.failure(
                      key: chunk[i].idempotencyKey,
                      error: 'invalid_lines',
                    )
                  : BatchRowOutcome.success(
                      key: chunk[i].idempotencyKey,
                      serverId: 'srv-${chunk[i].entityId}',
                      serverUpdatedAt: 7,
                    ),
          ]);
        },
      );

      final report = await engineWith(transport).runPush();

      expect(report.acked.length, 19);
      expect(report.failed, 1);
      expect(report.acked.map((e) => e.outboxId), isNot(contains(badRow.id)));
      final bad = await rowOf(badRow.id);
      expect(bad.status, OutboxStatus.failed);
      expect(bad.retryCount, 0); // markFailedFinal: attempts never burned
      expect(bad.lastError, 'invalid_lines');
      for (final r in rows.where((r) => r.id != badRow.id)) {
        expect((await rowOf(r.id)).status, OutboxStatus.acked);
      }
    },
  );

  test(
    '2a. mixed outcome: row #7 quote_not_editable — only #7 final-parked, 19 acked',
    () async {
      final rows = [for (var i = 0; i < 20; i++) await enqueue('q$i')];
      final badRow = rows[6]; // the 7th row, oldest-first order
      final transport = FakeBatchTransport(
        handler: (chunk) async {
          return BatchPushOutcome.ok([
            for (var i = 0; i < chunk.length; i++)
              i == 6
                  ? BatchRowOutcome.failure(
                      key: chunk[i].idempotencyKey,
                      error: 'quote_not_editable',
                    )
                  : BatchRowOutcome.success(
                      key: chunk[i].idempotencyKey,
                      serverId: 'srv-${chunk[i].entityId}',
                      serverUpdatedAt: 7,
                    ),
          ]);
        },
      );

      final report = await engineWith(transport).runPush();

      expect(report.acked.length, 19);
      expect(report.failed, 1);
      expect(report.acked.map((e) => e.outboxId), isNot(contains(badRow.id)));
      final bad = await rowOf(badRow.id);
      expect(bad.status, OutboxStatus.failed);
      expect(bad.retryCount, 0); // markFailedFinal: attempts never burned
      expect(bad.lastError, 'quote_not_editable');
      for (final r in rows.where((r) => r.id != badRow.id)) {
        expect((await rowOf(r.id)).status, OutboxStatus.acked);
      }
    },
  );

  test(
    '2b. mixed outcome: row #7 unsupported_type — only #7 final-parked, 19 acked',
    () async {
      final rows = [for (var i = 0; i < 20; i++) await enqueue('q$i')];
      final badRow = rows[6]; // the 7th row, oldest-first order
      final transport = FakeBatchTransport(
        handler: (chunk) async {
          return BatchPushOutcome.ok([
            for (var i = 0; i < chunk.length; i++)
              i == 6
                  ? BatchRowOutcome.failure(
                      key: chunk[i].idempotencyKey,
                      error: 'unsupported_type',
                    )
                  : BatchRowOutcome.success(
                      key: chunk[i].idempotencyKey,
                      serverId: 'srv-${chunk[i].entityId}',
                      serverUpdatedAt: 7,
                    ),
          ]);
        },
      );

      final report = await engineWith(transport).runPush();

      expect(report.acked.length, 19);
      expect(report.failed, 1);
      expect(report.acked.map((e) => e.outboxId), isNot(contains(badRow.id)));
      final bad = await rowOf(badRow.id);
      expect(bad.status, OutboxStatus.failed);
      expect(bad.retryCount, 0); // markFailedFinal: attempts never burned
      expect(bad.lastError, 'unsupported_type');
      for (final r in rows.where((r) => r.id != badRow.id)) {
        expect((await rowOf(r.id)).status, OutboxStatus.acked);
      }
    },
  );

  test('3. whole-batch 429: all rows retryable + backoff respected', () async {
    final rows = [for (var i = 0; i < 5; i++) await enqueue('q$i')];
    var answer = BatchPushOutcome.retryable('HTTP 429');
    final transport = FakeBatchTransport(handler: (_) async => answer);
    final engine = engineWith(transport);

    final first = await engine.runPush();
    expect(first.failed, 5);
    expect(first.acked, isEmpty);
    for (final r in rows) {
      final row = await rowOf(r.id);
      expect(row.status, OutboxStatus.pending);
      expect(row.retryCount, 1);
      expect(row.lastError, 'HTTP 429');
    }

    // Same trigger instant: backoff (2s) not elapsed  no new call.
    await engine.runPush();
    expect(transport.batchCalls.length, 1);

    // After the backoff all rows are eligible and succeed together.
    stubNow = stubNow.add(const Duration(seconds: 3));
    answer = BatchPushOutcome.ok([
      for (final r in rows)
        BatchRowOutcome.success(
          key: r.idempotencyKey,
          serverId: 'srv',
          serverUpdatedAt: 9,
        ),
    ]);
    final third = await engine.runPush();
    expect(transport.batchCalls.length, 2);
    expect(third.acked.length, 5);
    expect(third.failed, 0);
  });

  test(
    '4. envelope-final 400: ALL rows park terminally, attempts untouched',
    () async {
      final rows = [for (var i = 0; i < 5; i++) await enqueue('q$i')];
      final transport = FakeBatchTransport(
        handler: (_) async => BatchPushOutcome.rejected('HTTP 400'),
      );

      final report = await engineWith(transport).runPush();

      expect(report.failed, 5);
      for (final r in rows) {
        final row = await rowOf(r.id);
        expect(row.status, OutboxStatus.failed);
        expect(row.retryCount, 0);
        expect(row.lastError, 'HTTP 400');
      }

      // Terminal: later triggers never select them, never call again.
      await engineWith(transport).runPush();
      expect(transport.batchCalls.length, 1);
    },
  );

  test(
    '5. crash-replay: response lost -> syncing -> recover -> resend echoes originals, zero duplicates',
    () async {
      final rows = [for (var i = 0; i < 8; i++) await enqueue('q$i')];
      // Stateful fake server: dedup store keyed by idempotency_key.
      final serverStore = <String, (String, int)>{};
      var loseResponse = true;
      final transport = FakeBatchTransport(
        handler: (chunk) async {
          if (loseResponse) {
            // Server commits every row, then the response is lost in transit.
            for (final r in chunk) {
              serverStore[r.idempotencyKey] = ('srv-${r.entityId}', 1000);
            }
            loseResponse = false;
            return BatchPushOutcome.retryable('connection lost mid-response');
          }
          // Resend: existing keys get their ORIGINAL row echoed back (per-row
          // `on conflict (id) do nothing` + fallback select semantics).
          BatchRowOutcome verdict(SyncOutboxData r) {
            final existing = serverStore[r.idempotencyKey];
            if (existing != null) {
              return BatchRowOutcome.success(
                key: r.idempotencyKey,
                serverId: existing.$1,
                serverUpdatedAt: existing.$2,
              );
            }
            serverStore[r.idempotencyKey] = ('srv-${r.entityId}', 1000);
            return BatchRowOutcome.success(
              key: r.idempotencyKey,
              serverId: 'srv-${r.entityId}',
              serverUpdatedAt: 1000,
            );
          }

          return BatchPushOutcome.ok([for (final r in chunk) verdict(r)]);
        },
      );
      final engine = engineWith(transport);

      // Cycle 1: server committed, client saw only a retryable failure.
      final first = await engine.runPush();
      expect(first.failed, 8);
      expect(serverStore.length, 8);

      // The crash: client dies before applying anything  rows stuck `syncing`.
      await svc.markSyncing(rows.map((r) => r.id));
      final recovered = await engine.recover();
      expect(recovered, 8);

      // Cycle 2 (after restart + backoff): originals echoed, nothing duplicated.
      stubNow = stubNow.add(const Duration(seconds: 3));
      final second = await engine.runPush();
      expect(transport.batchCalls.length, 2);
      expect(second.failed, 0);
      expect(second.acked.length, 8);
      expect(second.acked.every((a) => a.serverUpdatedAt == 1000), isTrue);
      expect(serverStore.length, 8); // zero duplicates
      for (final r in rows) {
        final row = await rowOf(r.id);
        expect(row.status, OutboxStatus.acked);
        expect(serverStore[r.idempotencyKey]!.$1, 'srv-${r.entityId}');
      }
    },
  );

  test(
    '6. correlation-by-key: SHUFFLED response order still acks correctly',
    () async {
      final rows = [for (var i = 0; i < 6; i++) await enqueue('q$i')];
      final transport = FakeBatchTransport(
        handler: (chunk) async {
          // Reverse the verdict order  index matching would mis-ack every row.
          final verdicts = [
            for (final r in chunk)
              BatchRowOutcome.success(
                key: r.idempotencyKey,
                serverId: 'srv-${r.entityId}',
                serverUpdatedAt: 7,
              ),
          ].reversed.toList();
          return BatchPushOutcome.ok(verdicts);
        },
      );

      final report = await engineWith(transport).runPush();

      expect(report.failed, 0);
      final byOutbox = {for (final a in report.acked) a.outboxId: a.serverId};
      for (final r in rows) {
        expect(byOutbox[r.id], 'srv-${r.entityId}');
        expect((await rowOf(r.id)).status, OutboxStatus.acked);
      }
    },
  );

  test(
    '7. row missing from the response is retried, never silently acked',
    () async {
      final a = await enqueue('qa');
      final b = await enqueue('qb');
      final transport = FakeBatchTransport(
        handler: (chunk) async {
          // Contract gap: only the FIRST row gets a verdict, the second is omitted.
          return BatchPushOutcome.ok([
            BatchRowOutcome.success(
              key: chunk.first.idempotencyKey,
              serverId: 'srv-a',
              serverUpdatedAt: 1,
            ),
          ]);
        },
      );

      final report = await engineWith(transport).runPush();

      expect(report.acked.single.outboxId, a.id);
      expect(report.failed, 1);
      final omitted = await rowOf(b.id);
      expect(omitted.status, OutboxStatus.pending);
      expect(omitted.retryCount, 1);
      expect(omitted.lastError, 'missing_row_verdict');
    },
  );

  test(
    '8. chunking by bytes: 20 rows x ~10KB -> 5 calls of 4, all acked',
    () async {
      final rows = [
        for (var i = 0; i < 20; i++)
          await enqueue('q$i', '{"pad":"${'x' * 10000}"}'),
      ];
      final transport = FakeBatchTransport();
      final report = await engineWith(transport).runPush();

      expect(transport.batchCalls.length, 5);
      expect(transport.batchCalls.every((c) => c.length == 4), isTrue);
      expect(report.attempted, 20);
      expect(report.failed, 0);
      for (final r in rows) {
        expect((await rowOf(r.id)).status, OutboxStatus.acked);
      }
    },
  );

  test('9. chunking by count across cycles: 21 rows -> 20 then 1', () async {
    final rows = [for (var i = 0; i < 21; i++) await enqueue('q$i')];
    final transport = FakeBatchTransport();
    final engine = engineWith(transport);

    final first = await engine.runPush();
    expect(transport.batchCalls.length, 1);
    expect(transport.batchCalls.single.length, 20);
    expect(first.acked.length, 20);

    final second = await engine.runPush();
    expect(transport.batchCalls.length, 2);
    expect(transport.batchCalls.last.length, 1);
    expect(second.acked.single.outboxId, rows[20].id);
    expect((await rowOf(rows[20].id)).status, OutboxStatus.acked);
  });

  test('10. a single oversized row still ships alone (liveness)', () async {
    final big = await enqueue('big', '{"pad":"${'x' * 60000}"}');
    final transport = FakeBatchTransport();
    final chunks = SyncEngine.chunkRows([big]);
    expect(chunks.length, 1);
    expect(chunks.single.length, 1);

    final report = await engineWith(transport).runPush();
    expect(transport.batchCalls.length, 1);
    expect(report.acked.single.outboxId, big.id);
  });

  test(
    '11. chunkRows pure math: oversized row splits the stream around it',
    () async {
      final big = await enqueue('big', '{"pad":"${'x' * 60000}"}');
      final small1 = await enqueue('s1');
      final small2 = await enqueue('s2');
      final chunks = SyncEngine.chunkRows([big, small1, small2]);
      expect(chunks.length, 2);
      expect(chunks[0].map((r) => r.entityId), ['big']);
      expect(chunks[1].map((r) => r.entityId), ['s1', 's2']);
    },
  );
}
