import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/product_pull_mapper.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';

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

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 100));

  test('counter follows the outbox stream', () async {
    final cubit = await makeCubit();
    await settle();
    expect(cubit.state.pending, 0);
    await outbox.enqueue(
        entityType: 'quote', entityId: 'q1', operation: SyncOperation.create, payloadJson: '{}');
    await settle();
    expect(cubit.state.pending, 1);
  });

  test('syncNow pushes, acks, stamps lastSuccess', () async {
    final cubit = await makeCubit();
    await outbox.enqueue(
        entityType: 'quote', entityId: 'q1', operation: SyncOperation.create, payloadJson: '{}');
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

  test('syncAfterWrite debounces rapid writes into one push', () async {
    final cubit = await makeCubit();
    await outbox.enqueue(
        entityType: 'quote', entityId: 'q1', operation: SyncOperation.create, payloadJson: '{}');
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
        entityType: 'quote', entityId: 'q1', operation: SyncOperation.create, payloadJson: '{}');
    await outbox.markSyncing([row.id]); // simulated crash mid-batch
    await cubit.initialSync();
    expect(pushT.calls, 1); // recovered to pending, then pushed
    expect(cubit.state.pending, 0);
  });

  test('pullCatalog applies newer server prices then reloads UI', () async {
    final cubit = await makeCubit();
    var reloaded = false;
    pullT.onFetch = () => [
          {'code': '229', 'retail_price': 99, 'server_updated_at': 999999}
        ];
    await cubit.pullCatalog(onPulled: () async => reloaded = true);
    expect(pullT.calls, greaterThan(0));
    expect(reloaded, isTrue);
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.retailPrice, 99.0);
  });

  test('applier skips older records and unknown codes', () async {
    await applyProductRecords(db, supplies, [
      {'code': '229', 'retail_price': 1, 'server_updated_at': 1}, // older than seeded? seed has none
    ]);
    // Seed rows carry no server_updated_at → null counts as unwritten: applies.
    final repo = ProductRepository(db: db, company: supplies);
    expect((await repo.byCode('229'))!.retailPrice, 1.0);
    await applyProductRecords(db, supplies, [
      {'code': '229', 'retail_price': 2, 'server_updated_at': 1}, // same ts → skip
      {'code': 'NOPE', 'retail_price': 5, 'server_updated_at': 9}, // unknown → ignore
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
}
