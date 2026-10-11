import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'fakes.dart';

/// S-FIX-4/5 (shop bug-hunt SYNC wave): an ACTIVE first sync renders in the
/// calm branch, and the relative ago label keeps ticking after mount.
/// Additive file  frozen tests untouched.
void main() {
  late AppDatabase db;
  late OutboxService outbox;
  late FakePushTransport pushT;
  late FakePullTransport pullT;
  late ManualConnectivity connectivity;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    outbox = OutboxService(db: db, company: supplies);
    pushT = FakePushTransport();
    pullT = FakePullTransport();
    connectivity = ManualConnectivity();
  });

  tearDown(() async {
    connectivity.dispose();
    await db.close();
  });

  Future<void> pumpBanner(WidgetTester t, SyncBanner banner, SyncCubit cubit) =>
      t.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: BlocProvider.value(value: cubit, child: banner),
          ),
        ),
      );

  SyncCubit makeCubit({SyncTransport? pushOverride}) => SyncCubit(
    push: SyncEngine(outbox: outbox, transport: pushOverride ?? pushT),
    pull: PullEngine(outbox: outbox, transport: pullT),
    quotesPull: PullEngine(outbox: outbox, transport: pullT),
    quotesApply: (_) async {},
    outbox: outbox,
    connectivity: connectivity,
    productsApply: (_) async {},
  );

  testWidgets(
    'S-FIX-5: the ago label re-renders when the injected tick crosses a bucket',
    (t) async {
      final cubit = makeCubit();
      try {
        await outbox.enqueue(
          entityType: 'quote',
          entityId: 'q1',
          operation: SyncOperation.create,
          payloadJson: '{}',
        );
        await cubit.syncNow(); // stamps lastSuccess = real now

        // Clock = lastSuccess + an offset the TEST controls. Rebuilding with
        // a bigger offset must show the older bucket  but only once a tick
        // actually triggers a rebuild.
        var offset = Duration.zero;
        final banner = SyncBanner(
          agoTickInterval: const Duration(milliseconds: 40),
          now: () => (cubit.state.lastSuccess ?? DateTime(2026)).add(offset),
        );
        await pumpBanner(t, banner, cubit);
        expect(find.textContaining('آخر مزامنة: الآن'), findsOneWidget);

        offset = const Duration(minutes: 5);
        // 20ms steps  a single big pump misses boundary-due timers
        // (house lesson). 20ms < 40ms interval: no tick yet, NO rebuild.
        await t.pump(const Duration(milliseconds: 20));
        expect(find.textContaining('آخر مزامنة: الآن'), findsOneWidget);

        // Past the ONE boundary: the tick fires, setState re-renders, and
        // the label moves to the 5-minute bucket.
        await t.pump(const Duration(milliseconds: 20));
        await t.pump(const Duration(milliseconds: 20));
        expect(find.textContaining('قبل 5 د'), findsOneWidget);
        expect(find.textContaining('آخر مزامنة: الآن'), findsNothing);
      } finally {
        await cubit.close();
        await t.pump(const Duration(milliseconds: 200));
      }
    },
  );

  testWidgets('S-FIX-4 (debug pin): an active first sync renders the row', (
    t,
  ) async {
    // Hold the push mid-flight: syncing=true, lastSuccess=null, pending>0 
    // the first-launch pull in progress. In DEBUG the calm row must render
    // (kDebugMode is const-true here; the release-only shrink branch is
    // provable by inspection: the added !s.syncing term keeps an active
    // first sync out of the shrink).
    final gate = Completer<void>();
    final held = _GatedPushTransport(gate);
    final cubit = makeCubit(pushOverride: held);
    try {
      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      final pushing = cubit.syncNow();
      await pumpBanner(t, const SyncBanner(), cubit);
      await t.pump(const Duration(milliseconds: 20));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('آخر مزامنة'), findsNothing);

      gate.complete();
      await pushing;
      await t.pump(const Duration(milliseconds: 20));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('آخر مزامنة'), findsOneWidget);
    } finally {
      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
    }
  });
}

/// Holds every push on a Completer so the syncing state is observable.
class _GatedPushTransport extends SyncTransport {
  final Completer<void> gate;
  _GatedPushTransport(this.gate);

  @override
  Future<PushOutcome> push(SyncOutboxData row) async {
    await gate.future;
    return PushSuccess(serverId: 'srv-${row.id}', serverUpdatedAt: 1);
  }
}
