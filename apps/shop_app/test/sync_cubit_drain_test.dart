import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'fakes.dart';

/// S-FIX-3 (shop bug-hunt SYNC wave): after a successful push, a still-full
/// outbox is drained with bounded extra engine calls  the long-offline
/// recovery tail used to wait for a next trigger that may never come while
/// the connection holds. Additive file  frozen tests untouched.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late OutboxService outbox;
  late FakePushTransport pushT;
  late FakePullTransport pullT;
  late ManualConnectivity connectivity;
  final cubits = <SyncCubit>[];

  SyncCubit makeCubit() {
    final cubit = SyncCubit(
      push: SyncEngine(outbox: outbox, transport: pushT),
      pull: PullEngine(outbox: outbox, transport: pullT),
      quotesPull: PullEngine(outbox: outbox, transport: pullT),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: connectivity,
      productsApply: (_) async {},
      writeDebounce: const Duration(milliseconds: 10),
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
  });

  tearDown(() async {
    for (final c in cubits) {
      await c.close();
    }
    cubits.clear();
    connectivity.dispose();
    await db.close();
  });

  test('S-FIX-3: a 25-row backlog drains in bounded extra batches', () async {
    final cubit = makeCubit();
    for (var i = 0; i < 25; i++) {
      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q$i',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
    }

    await cubit.syncNow();

    // runPush ships ONE batch of 20 per trigger; the drain loop runs the
    // second batch (5 rows) in the SAME trigger. Every transport push is
    // per-row through the batch fallback: 20 + 5 calls.
    expect(pushT.calls, 25);
    expect(await outbox.pendingCount(), 0);
    expect(cubit.state.pending, 0);
  });

  test('S-FIX-3: retryable rows in backoff are never hammered', () async {
    final cubit = makeCubit();
    for (var i = 0; i < 3; i++) {
      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q$i',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
    }
    pushT.onPush = (row) => const PushFailure(
      message: 'HTTP 503',
      retryable: true,
    );

    await cubit.syncNow();

    // First push: 3 rows, all parked back in pending (backoff). The drain
    // sees pending > 0, runs ONE more engine call  an empty batch (the 2s
    // backoff just started)  and stops. No 25x hammering.
    expect(pushT.calls, 3);
    expect(await outbox.pendingCount(), 3);
  });
}
