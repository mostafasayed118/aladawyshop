import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'fakes.dart';

/// S-FIX-11/12 (shop bug-hunt SYNC wave): refreshCount stays honest (a
/// COUNT hiccup logs, never re-marks a successful sync failed) and the
/// initialSync scopes are isolated (a products failure must not veto the
/// quotes pull). Additive file  frozen tests untouched.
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

  test(
    'S-FIX-11: a failed COUNT read logs a warning, writes no lastError',
    () async {
      final cubit = makeCubit();
      final entries = <AdawyLogEntry>[];
      final prevSink = AdawyLog.sink;
      AdawyLog.sink = _CapturingSink(entries);
      try {
        // The count source is dead: a COUNT-query hiccup.
        await db.close();
        await cubit.refreshCount();
      } finally {
        AdawyLog.sink = prevSink;
      }

      // The honest part: lastError is NOT re-marked (a successful sync must
      // never read as failed because of a counter hiccup).
      expect(cubit.state.lastError, isNull);
      expect(
        entries.where((e) => e.message.contains('pending_count_failed')),
        isNotEmpty,
        reason: 'the failure is still LOUD in the log channel',
      );
    },
  );

  test(
    'S-FIX-12: a failed products pull does not veto the quotes pull',
    () async {
      final cubit = makeCubit();
      pullT.onFetch = () => throw StateError('secret-boom');

      await cubit.initialSync();

      // Both scopes were attempted (products window + quotes window), the
      // first error surfaces, and it stays generic (no raw exception text).
      expect(pullT.calls, 2);
      expect(cubit.state.lastError, isNotNull);
      expect(cubit.state.lastError, isNot(contains('secret-boom')));
      expect(cubit.state.syncing, isFalse);
    },
  );
}

/// AdawyLog test sink  captures entries instead of dart:developer log.
class _CapturingSink implements AdawyLogSink {
  final List<AdawyLogEntry> entries;
  _CapturingSink(this.entries);

  @override
  void emit(AdawyLogEntry entry) => entries.add(entry);
}
