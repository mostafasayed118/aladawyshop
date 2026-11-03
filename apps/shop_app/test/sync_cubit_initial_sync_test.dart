import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_bootstrap.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'fakes.dart';

/// S-FIX-1/2 (shop bug-hunt SYNC wave): the initialSync single-flight gate
/// and the close/escape guards. Additive file  frozen tests untouched.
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

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  test(
    'S-FIX-1: a racing initialSync re-entry never doubles the sequence',
    () async {
      final cubit = makeCubit();
      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      pullT.onFetch = () => [
        {'code': '229', 'retail_price': 77, 'server_updated_at': 888},
      ];

      // The first call sets the gate synchronously at entry, so this second
      // (unawaited) call must return at once  ONE recover+push+pull sequence.
      final first = cubit.initialSync();
      await cubit.initialSync();
      await first;
      await settle();

      expect(pushT.calls, 1, reason: 'the push ran exactly once');
      // products + quotes scopes, each one data page + one empty window page.
      expect(pullT.calls, 4, reason: 'ONE pull sequence, not two');
      expect(await outbox.pendingCount(), 0);
    },
  );

  test('S-FIX-2: syncNow after close is a silent no-op (emit guard)', () async {
    final cubit = makeCubit();
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    await cubit.close();

    // Pre-fix this threw (emit-after-close); the guard returns instead.
    await cubit.syncNow();
    expect(pushT.calls, 0);
  });

  testWidgets(
    'S-FIX-2: a bootstrap callback throw never becomes a zone error',
    (t) async {
      final cubit = makeCubit();
      // No CatalogCubit above SyncBootstrap: the .then reload callback throws
      // ProviderNotFoundException  the catchError belt must swallow it.
      await t.pumpWidget(
        BlocProvider<SyncCubit>.value(
          value: cubit,
          child: const SyncBootstrap(child: SizedBox()),
        ),
      );
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
      expect(t.takeException(), isNull);
    },
  );
}
