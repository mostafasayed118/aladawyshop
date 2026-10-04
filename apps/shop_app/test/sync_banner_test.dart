import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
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

/// SHOP-R1 gate: the calm presence (subtle relative last-synced line +
/// pending-changes badge) replaces the always-prominent banner; the
/// prominent GlassCard survives ONLY for real failures (offline / lastError
/// / failed rows — the kept §8 failure states). The badge tap drives the
/// existing syncNow — no engine changes.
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

  test('SHOP-R1: relative ago label — now/minute/hour/day buckets, AR + EN', () {
    final ar = const AppStrings('ar');
    final en = const AppStrings('en');
    final now = DateTime(2026, 10, 4, 12);
    expect(SyncBanner.agoLabel(now, now, ar), 'آخر مزامنة: الآن');
    expect(
      SyncBanner.agoLabel(
        now.subtract(const Duration(minutes: 5)),
        now,
        ar,
      ),
      'آخر مزامنة: قبل 5 د',
    );
    expect(
      SyncBanner.agoLabel(
        now.subtract(const Duration(minutes: 5)),
        now,
        en,
      ),
      'Last synced: 5m ago',
    );
    expect(
      SyncBanner.agoLabel(
        now.subtract(const Duration(minutes: 90)),
        now,
        ar,
      ),
      'آخر مزامنة: قبل 1 س',
    );
    expect(
      SyncBanner.agoLabel(
        now.subtract(const Duration(hours: 3)),
        now,
        en,
      ),
      'Last synced: 3h ago',
    );
    expect(
      SyncBanner.agoLabel(now.subtract(const Duration(hours: 26)), now, ar),
      'آخر مزامنة: قبل 1 ي',
    );
    expect(
      SyncBanner.agoLabel(now.subtract(const Duration(days: 3)), now, en),
      'Last synced: 3d ago',
    );
  });

  testWidgets('SHOP-R1: calm presence — badge counts the outbox, no card', (
    t,
  ) async {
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

      // The prominent banner is GONE in the calm state.
      expect(find.byType(GlassCard), findsNothing);
      expect(find.text('متصل'), findsNothing);
      expect(find.text('مزامنة الآن'), findsNothing);
      // Pending-changes badge shows the outbox count (pending-count path).
      expect(find.text('2'), findsOneWidget);

      // The badge tap IS the manual push — the existing syncNow path.
      await t.tap(find.text('2'));
      await t.pumpAndSettle();
      expect(pushT.calls, 2); // one transport push per pending row
      expect(find.text('2'), findsNothing);
      expect(find.textContaining('آخر مزامنة: الآن'), findsOneWidget);
    } finally {
      // Drift's stream-cancel schedules a fake-zone timer — flush it before
      // the framework's !timersPending invariant runs.
      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
    }
  });

  testWidgets('offline keeps the prominent card, button disabled', (t) async {
    connectivity.setOnline(false);
    final cubit = makeCubit();
    try {
      await pumpBanner(t, cubit);
      await t.pumpAndSettle();

      // A real failure state stays prominent (the kept §8 card).
      expect(find.byType(GlassCard), findsOneWidget);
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
    'TASK 33-S3: failed rows keep the prominent card + a retry button that drains them',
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

        // Failed rows are a REAL failure — the card stays.
        expect(find.byType(GlassCard), findsOneWidget);
        expect(find.text('فشل مزامنة 2 عنصر'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);
        // The retry button replaces sync-now while failed rows exist.
        expect(find.text('مزامنة الآن'), findsNothing);

        await t.tap(find.text('إعادة المحاولة'));
        await t.pumpAndSettle();
        expect(pushT.calls, 2);
        expect(find.textContaining('فشل مزامنة'), findsNothing);
        // Drained → back to the calm presence (relative last-synced).
        expect(find.byType(GlassCard), findsNothing);
        expect(find.textContaining('آخر مزامنة: الآن'), findsOneWidget);
      } finally {
        await cubit.close();
        await t.pump(const Duration(milliseconds: 200));
      }
    },
  );
}
