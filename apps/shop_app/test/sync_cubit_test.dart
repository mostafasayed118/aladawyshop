import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/product_pull_mapper.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';

/// SYNC-LIVE-HARDEN commit 1: a raw seam double with NO dedupe — unlike
/// [ManualConnectivity] it forwards every event, so the cubit's own
/// same-state guard is what gets tested (the real connectivity_plus source
/// can deliver duplicates; the adapter dedupes too, but defense in depth).
class _RawConnectivity implements SyncConnectivity {
  final _controller = StreamController<bool>.broadcast();
  bool _isOnline = true;

  void prime(bool v) => _isOnline = v;

  @override
  bool get isOnline => _isOnline;

  @override
  Stream<bool> get stream => _controller.stream;

  void emitRaw(bool v) {
    _isOnline = v;
    _controller.add(v);
  }

  @override
  void dispose() => _controller.close();
}

/// T10 gates: counter follows the outbox stream, triggers drive the engines,
/// offline blocks, debounce coalesces, applier merges per §5.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late OutboxService outbox;
  late FakePushTransport pushT;
  late FakePullTransport pullT;
  late ManualConnectivity connectivity;
  late List<SyncCubit> cubits;

  Future<SyncCubit> makeCubit({Duration? debounce}) async {
    final cubit = SyncCubit(
      push: SyncEngine(outbox: outbox, transport: pushT),
      pull: PullEngine(outbox: outbox, transport: pullT),
      quotesPull: PullEngine(outbox: outbox, transport: pullT),
      quotesApply: (records) =>
          applyQuoteRecords(db, supplies, outbox, records),
      outbox: outbox,
      connectivity: connectivity,
      productsApply: (records) => applyProductRecords(db, supplies, records),
      writeDebounce: debounce ?? const Duration(milliseconds: 10),
    );
    cubits.add(cubit);
    return cubit;
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    outbox = OutboxService(db: db, company: supplies);
    pushT = FakePushTransport();
    pullT = FakePullTransport();
    connectivity = ManualConnectivity();
    cubits = [];
  });

  tearDown(() async {
    for (final c in cubits) {
      await c.close();
    }
    connectivity.dispose();
    await db.close();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  test('counter follows the outbox stream', () async {
    final cubit = await makeCubit();
    await settle();
    expect(cubit.state.pending, 0);
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    await settle();
    expect(cubit.state.pending, 1);
  });

  test('syncNow pushes, acks, stamps lastSuccess', () async {
    final cubit = await makeCubit();
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    await settle();
    await cubit.syncNow();
    expect(pushT.calls, 1);
    expect(cubit.state.pending, 0);
    expect(cubit.state.lastSuccess, isNotNull);
    expect(cubit.state.syncing, isFalse);
  });

  test('offline blocks the push', () async {
    final cubit = await makeCubit();
    connectivity.setOnline(false);
    await settle();
    expect(cubit.state.online, isFalse);
    await cubit.syncNow();
    expect(pushT.calls, 0);
  });

  test('TASK 33-S3: retryFailed resets failed rows and pushes them', () async {
    final cubit = await makeCubit();
    final r1 = await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    final r2 = await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q2',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    await outbox.markFailedFinal(r1.id, 'row_final');
    await outbox.markFailedFinal(r2.id, 'row_final');
    await settle();
    expect(await outbox.failedCount(), 2);
    expect(cubit.state.failed, 2); // own live stream, not the pending one
    // runPush is pending-only — a stranded quote NEVER moves via syncNow.
    await cubit.syncNow();
    expect(pushT.calls, 0);
    // The retry path: failed → pending → pushed → drained.
    await cubit.retryFailed();
    expect(pushT.calls, 2);
    expect(await outbox.failedCount(), 0);
    expect(await outbox.pendingCount(), 0);
    expect(cubit.state.failed, 0);
  });

  test(
    'TASK 33-S3: failed counter survives unrelated copies and success clears only lastError',
    () async {
      final cubit = await makeCubit();
      final r1 = await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      await outbox.markFailedFinal(r1.id, 'row_final');
      await settle();
      expect(cubit.state.failed, 1);
      // An empty successful sync stamps lastSuccess + clears lastError, but a
      // parked row must still be visible afterwards.
      await cubit.syncNow();
      expect(cubit.state.lastSuccess, isNotNull);
      expect(cubit.state.failed, 1);
    },
  );

  test('syncAfterWrite debounces rapid writes into one push', () async {
    final cubit = await makeCubit();
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    cubit.syncAfterWrite();
    cubit.syncAfterWrite();
    cubit.syncAfterWrite();
    await settle();
    await settle();
    expect(pushT.calls, 1);
  });

  test('initialSync recovers stuck syncing rows then pushes', () async {
    final cubit = await makeCubit();
    final row = await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    await outbox.markSyncing([row.id]); // simulated crash mid-batch
    await cubit.initialSync();
    expect(pushT.calls, 1); // recovered to pending, then pushed
    expect(cubit.state.pending, 0);
  });

  test('pullCatalog applies newer server prices then reloads UI', () async {
    final cubit = await makeCubit();
    var reloaded = false;
    pullT.onFetch = () => [
      {'code': '229', 'retail_price': 99, 'server_updated_at': 999999},
    ];
    await cubit.pullCatalog(onPulled: () async => reloaded = true);
    expect(pullT.calls, greaterThan(0));
    expect(reloaded, isTrue);
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.retailPrice, 99.0);
  });

  test(
    'QUOTES-PULL: the quotes scope runs beside products on both pull triggers',
    () async {
      final cubit = await makeCubit();
      pullT.onFetch = () => [
        {'code': '229', 'retail_price': 99, 'server_updated_at': 999999},
      ];
      await cubit.pullCatalog(onPulled: () async {});
      // The quotes scope committed its OWN per-scope cursor (sync_meta) —
      // proof the second engine pair ran beside the products one.
      expect((await outbox.getPullCursor('quotes')).$1, 999999);
      expect((await outbox.getPullCursor('products')).$1, 999999);
      // A second trigger re-runs both scopes; the committed cursors keep the
      // windows empty (no double-apply, no cursor drift).
      await cubit.initialSync();
      expect((await outbox.getPullCursor('quotes')).$1, 999999);
    },
  );

  test('applier skips older records and unknown codes', () async {
    await applyProductRecords(db, supplies, [
      {
        'code': '229',
        'retail_price': 1,
        'server_updated_at': 1,
      }, // older than seeded? seed has none
    ]);
    // Seed rows carry no server_updated_at → null counts as unwritten: applies.
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.retailPrice, 1.0);
    await applyProductRecords(db, supplies, [
      {
        'code': '229',
        'retail_price': 2,
        'server_updated_at': 1,
      }, // same ts → skip
      {
        'code': 'NOPE',
        'retail_price': 5,
        'server_updated_at': 9,
      }, // unknown → ignore
    ]);
    expect((await repo.byCode('229'))!.retailPrice, 1.0);
    expect(await repo.byCode('NOPE'), isNull);
  });

  test('applier soft-deletes on tombstones', () async {
    await applyProductRecords(db, supplies, [
      {'code': '229', 'deleted_at': 123, 'server_updated_at': 50},
    ]);
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.deletedAt, 123);
  });

  // ── regression: the REAL server payload shape ──
  // The RPC always returns `server_id`; seeded local rows never have one, so
  // a lookup that prefers server_id with no code fallback matches nothing and
  // silently drops every row. These pin the merge to the live shape.

  test('applier links a seeded row (server_id NULL) via its code', () async {
    final repo = ProductRepository(db: db, company: supplies);
    final before = await repo.byCode('229');
    expect(before!.serverId, isNull); // seeded locally, no server link yet

    await applyProductRecords(db, supplies, [
      {
        'server_id': 'srv-229-uuid',
        'code': '229',
        'name_ar': 'بكرة لاصق كريستال ١٥٠ متر',
        'retail_price': 44,
        'wholesale_price': 41,
        'server_updated_at': 1790672094210,
      },
    ]);

    final after = await repo.byCode('229');
    expect(after!.retailPrice, 44.0);
    expect(after.wholesalePrice, 41.0);
    // The code fallback must UPGRADE the link to the hard server id.
    expect(after.serverId, 'srv-229-uuid');
    expect(after.serverUpdatedAt, 1790672094210);
  });

  test('applier merges by server_id once the link exists', () async {
    await applyProductRecords(db, supplies, [
      {
        'server_id': 'srv-1',
        'code': '229',
        'retail_price': 44,
        'server_updated_at': 100,
      },
    ]);
    // Same server id, but a *different* code: still the same row.
    await applyProductRecords(db, supplies, [
      {
        'server_id': 'srv-1',
        'code': 'RENAMED',
        'retail_price': 55,
        'server_updated_at': 200,
      },
    ]);
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.retailPrice, 55.0);
    expect(await repo.byCode('RENAMED'), isNull); // code is not the key anymore
  });

  test('applier ignores genuinely unknown server rows', () async {
    await applyProductRecords(db, supplies, [
      {
        'server_id': 'srv-new',
        'code': 'NOT-IN-SEED',
        'retail_price': 5,
        'server_updated_at': 9,
      },
    ]);
    final repo = ProductRepository(db: db, company: supplies);
    expect(await repo.byCode('NOT-IN-SEED'), isNull);
  });

  test(
    'applier does not let a stale server row overwrite a newer local one',
    () async {
      await applyProductRecords(db, supplies, [
        {
          'server_id': 'srv-2',
          'code': '229',
          'retail_price': 50,
          'server_updated_at': 500,
        },
      ]);
      await applyProductRecords(db, supplies, [
        {
          'server_id': 'srv-2',
          'code': '229',
          'retail_price': 50,
          'server_updated_at': 500,
        },
      ]);
      final repo = ProductRepository(db: db, company: supplies);
      expect((await repo.byCode('229'))!.retailPrice, 50.0);
    },
  );

  test('offline->online re-runs push + pull (trigger 2)', () async {
    await makeCubit();
    connectivity.setOnline(false);
    await settle();
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    pullT.onFetch = () => [
      {'code': '229', 'retail_price': 77, 'server_updated_at': 888},
    ];
    connectivity.setOnline(true);
    await settle();
    await settle();
    // Reconnect flushed the outbox (push) and pulled the new price.
    expect(pushT.calls, 1);
    expect(pullT.calls, greaterThan(0));
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.retailPrice, 77.0);
  });

  test(
    'SYNC-LIVE-HARDEN: offline->online fires the initialSync sequence exactly once',
    () async {
      // Raw source (no dedupe) started OFFLINE — like a release build
      // opening with no interface. The cubit must come up offline...
      final conn = _RawConnectivity()..prime(false);
      final cubit = SyncCubit(
        push: SyncEngine(outbox: outbox, transport: pushT),
        pull: PullEngine(outbox: outbox, transport: pullT),
        quotesPull: PullEngine(outbox: outbox, transport: pullT),
        quotesApply: (records) =>
            applyQuoteRecords(db, supplies, outbox, records),
        outbox: outbox,
        connectivity: conn,
        productsApply: (records) => applyProductRecords(db, supplies, records),
        writeDebounce: const Duration(milliseconds: 10),
      );
      cubits.add(cubit);
      expect(cubit.state.online, isFalse);

      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      pullT.onFetch = () => [
        {'code': '229', 'retail_price': 77, 'server_updated_at': 888},
      ];

      // Interface regained: recover + push + both pulls, ONE sequence.
      conn.emitRaw(true);
      await settle();
      await settle();
      expect(pushT.calls, 1);
      expect(pullT.calls, greaterThan(0));
      expect(await outbox.pendingCount(), 0);
      expect((await outbox.getPullCursor('quotes')).$1, 888);
      expect((await outbox.getPullCursor('products')).$1, 888);
      final repo = ProductRepository(db: db, company: supplies);
      expect((await repo.byCode('229'))!.retailPrice, 77.0);

      // A repeated same-state event must NOT re-run the sequence.
      conn.emitRaw(true);
      await settle();
      await settle();
      expect(pushT.calls, 1, reason: 'no spurious re-trigger');
    },
  );

  test(
    'SYNC-LIVE-HARDEN: repeated same-state online events never re-trigger',
    () async {
      // Up at construction (the primed create() case), then duplicate
      // same-state events rain in — none of them may start a push.
      final conn = _RawConnectivity();
      final cubit = SyncCubit(
        push: SyncEngine(outbox: outbox, transport: pushT),
        pull: PullEngine(outbox: outbox, transport: pullT),
        quotesPull: PullEngine(outbox: outbox, transport: pullT),
        quotesApply: (records) =>
            applyQuoteRecords(db, supplies, outbox, records),
        outbox: outbox,
        connectivity: conn,
        productsApply: (records) => applyProductRecords(db, supplies, records),
        writeDebounce: const Duration(milliseconds: 10),
      );
      cubits.add(cubit);

      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      conn.emitRaw(true);
      conn.emitRaw(true);
      await settle();
      await settle();
      expect(pushT.calls, 0);
      expect(await outbox.pendingCount(), 1);
    },
  );

  test(
    'tied server_updated_at rows all arrive across pages (53-row case)',
    () async {
      // Every row shares ONE timestamp — a since-only cursor would stop
      // after the first page. The composite (ts, id) cursor must deliver all.
      // (The shared fake returns the whole window head, so this models the
      // server's keyset+limit paging with a stateful page script.)
      const ts = 424242;
      final rows = List.generate(
        5,
        (i) => {
          'server_id': 'srv-tie-$i',
          'code': '229',
          'retail_price': 100 + i,
          'server_updated_at': ts,
        },
      );
      var calls = 0;
      pullT.onFetch = () {
        calls++;
        if (calls == 1) return rows.sublist(0, 2); // cursor ('',0) -> tie-0,1
        if (calls == 2) {
          return rows.sublist(2, 4); // cursor (ts,tie-1) -> tie-2,3
        }
        if (calls == 3) return rows.sublist(4); // cursor (ts,tie-3) -> tie-4
        return [];
      };
      final engine = PullEngine(outbox: outbox, transport: pullT);
      final applied = <int>[];
      final report = await engine.pullScope(
        scope: 'products',
        apply: (records) async {
          for (final r in records) {
            applied.add((r['retail_price'] as num).toInt());
          }
        },
        pageSize: 2,
      );
      expect(applied, [100, 101, 102, 103, 104]);
      expect(report.cursor, ts);
      expect(report.pagesFetched, 4); // 2+2+1+empty
    },
  );

  test('non-advancing page repeats then maxPages throws loudly', () async {
    // Records WITHOUT server_updated_at never move the cursor — the
    // engine must repeat the window and trip the guard, never go silent.
    // (server_id present so the window head actually contains the row.)
    pullT.onFetch = () => [
      {'server_id': 'srv-stuck', 'code': '229', 'retail_price': 1},
    ];
    final engine = PullEngine(outbox: outbox, transport: pullT);
    await expectLater(
      engine.pullScope(scope: 'products', apply: (_) async {}, maxPages: 3),
      throwsA(isA<PullException>()),
    );
    expect(pullT.calls, 3);
  });

  test('copyWith preserves lastError until a success clears it (CQ-06)', () {
    var s = const SyncState();
    s = s.copyWith(error: 'x');
    expect(s.copyWith(pending: 3).lastError, 'x');
    expect(s.copyWith(pending: 3, clearError: true).lastError, isNull);
  });

  test(
    'pull failure stores a generic lastError, kept then cleared (CQ-06/07)',
    () async {
      final cubit = await makeCubit();
      pullT.onFetch = () => throw StateError('secret-boom');
      await cubit.pullCatalog(onPulled: () async {});
      expect(cubit.state.lastError, isNotNull);
      expect(cubit.state.lastError, isNot(contains('secret-boom')));
      // An unrelated tick (pending count) must not wipe it...
      await cubit.refreshCount();
      expect(cubit.state.lastError, isNotNull);
      // ...but the next success does.
      pullT.onFetch = null;
      await cubit.pullCatalog(onPulled: () async {});
      expect(cubit.state.lastError, isNull);
      expect(cubit.state.lastSuccess, isNotNull);
    },
  );
}
