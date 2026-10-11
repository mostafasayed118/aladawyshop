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

/// S-FIX-7 (shop bug-hunt SYNC wave): the failure-card micro-gaps  the
/// pending badge announces itself as a sync-now button, and the first-paint
/// subtitle no longer reads as a zero-count "pending sync" line. Additive
/// file  frozen tests untouched.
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

  Future<void> pumpBanner(WidgetTester t, SyncCubit cubit) => t.pumpWidget(
    MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: BlocProvider.value(value: cubit, child: const SyncBanner()),
      ),
    ),
  );

  SyncCubit makeCubit() => SyncCubit(
    push: SyncEngine(outbox: outbox, transport: pushT),
    pull: PullEngine(outbox: outbox, transport: pullT),
    quotesPull: PullEngine(outbox: outbox, transport: pullT),
    quotesApply: (_) async {},
    outbox: outbox,
    connectivity: connectivity,
    productsApply: (_) async {},
  );

  testWidgets('S-FIX-7: the pending badge is announced as a sync-now button', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    final cubit = makeCubit();
    try {
      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      await pumpBanner(t, cubit);
      await t.pumpAndSettle();

      // The badge tap IS the manual push  announced with the EXISTING
      // syncNow string, and still driving the same cubit call. (The merged
      // Tooltip/Semantics node may concatenate labels  regex search.)
      final badge = find.bySemanticsLabel(RegExp('مزامنة الآن'));
      expect(badge, findsOneWidget);
      await t.tap(badge);
      await t.pumpAndSettle();
      expect(pushT.calls, 1);
    } finally {
      semantics.dispose();
      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
    }
  });

  testWidgets('S-FIX-7: first paint shows no zero-count pending line', (
    t,
  ) async {
    final cubit = makeCubit();
    try {
      connectivity.setOnline(false);
      await pumpBanner(t, cubit);
      await t.pumpAndSettle();

      // The kept failure card renders; its subtitle is an honest failure
      // line, never "0 بانتظار المزامنة" on a fresh offline paint.
      expect(find.text('غير متصل'), findsOneWidget);
      expect(find.text('تعذرت المزامنة'), findsOneWidget);
      expect(find.text('0 بانتظار المزامنة'), findsNothing);
    } finally {
      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
    }
  });
}
