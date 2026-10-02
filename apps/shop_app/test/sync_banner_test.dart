import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';

/// T10 gate (§8): banner mirrors connectivity + pending count + last success,
/// and the button drives the engine.
void main() {
  late AppDatabase db;
  late OutboxService outbox;
  late FakePushTransport pushT;
  late FakePullTransport pullT;
  late ManualConnectivity connectivity;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    outbox = OutboxService(db: db, company: supplies);
    pushT = FakePushTransport();
    pullT = FakePullTransport();
    connectivity = ManualConnectivity();
    sl.registerSingleton<ManualConnectivity>(connectivity);
  });

  tearDown(() async {
    await sl.reset();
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

  testWidgets('online + pending count + button pushes', (t) async {
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    await outbox.enqueue(
      entityType: 'quote',
      entityId: 'q2',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    final cubit = makeCubit();
    try {
      await pumpBanner(t, cubit);
      await t.pumpAndSettle();

      expect(find.text('متصل'), findsOneWidget);
      expect(find.text('2 بانتظار المزامنة'), findsOneWidget);

      await t.tap(find.text('مزامنة الآن'));
      await t.pumpAndSettle();
      expect(pushT.calls, 2); // one transport push per pending row
      expect(find.textContaining('آخر مزامنة ناجحة'), findsOneWidget);
    } finally {
      // Drift's stream-cancel schedules a fake-zone timer — flush it before
      // the framework's !timersPending invariant runs.
      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
    }
  });

  testWidgets('offline banner, button disabled', (t) async {
    connectivity.setOnline(false);
    final cubit = makeCubit();
    try {
      await pumpBanner(t, cubit);
      await t.pumpAndSettle();

      expect(find.text('غير متصل'), findsOneWidget);
      await t.tap(find.text('مزامنة الآن'));
      await t.pumpAndSettle();
      expect(pushT.calls, 0);
    } finally {
      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
    }
  });

  testWidgets(
    'TASK 33-S3: failed rows show a red count + retry button that drains them',
    (t) async {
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
      final cubit = makeCubit();
      try {
        await pumpBanner(t, cubit);
        await t.pumpAndSettle();

        expect(find.text('فشل مزامنة 2 عنصر'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);
        // The retry button replaces sync-now while failed rows exist.
        expect(find.text('مزامنة الآن'), findsNothing);

        await t.tap(find.text('إعادة المحاولة'));
        await t.pumpAndSettle();
        expect(pushT.calls, 2);
        expect(find.textContaining('فشل مزامنة'), findsNothing);
        expect(find.textContaining('آخر مزامنة ناجحة'), findsOneWidget);
      } finally {
        await cubit.close();
        await t.pump(const Duration(milliseconds: 200));
      }
    },
  );
}
