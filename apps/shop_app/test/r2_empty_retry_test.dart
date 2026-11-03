import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// UI-KIT-R1 adoption gates on the quotes history page (R2 wiring):
/// the FutureBuilder error surface carries the shared AdawyErrorRetryRow
/// (retry re-enters the honest windowed load), the empty surface carries
/// the shared AdawyEmptyState (CTA routes the home tab), and the
/// filtered-empty variant renders WITHOUT a CTA.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late FakeQuoteLifecycleTransport transport;
  final str = AppStrings('ar');

  Future<void> insertQuote(String id) => db
      .into(db.quotes)
      .insert(
        QuotesCompanion.insert(
          id: id,
          companyId: supplies.companyId,
          status: const Value('sent'),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );

  // AdawyAppBar reads context.canPop()  a Router must wrap every page.
  // '/home' is a probe: the empty-state CTA must land there (tab = go).
  Widget wrap(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home/quotes',
      routes: [
        GoRoute(
          path: '/home/quotes',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              // NOTIF N-UI harness patch: the history bell's provider.
              BlocProvider.value(value: silentCubit(db)),
            ],
            child: child,
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('HOME-PROBE')),
        ),
      ],
    ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<SyncSchemaDb>(db);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
      () => ProductRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteRepository>(
      () => _FlakyQuoteRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteItemRepository>(
      () => QuoteItemRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<OutboxService>(
      () => OutboxService(db: sl(), company: sl()),
    );
    transport = FakeQuoteLifecycleTransport();
    sl.registerLazySingleton<QuoteLifecycleService>(
      () => QuoteLifecycleService(
        quotes: sl(),
        transport: transport,
        resolveToken: () async => 'test.jwt.token',
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  testWidgets(
    'history load failure renders ErrorRetryRow; retry re-fires the windowed load',
    (t) async {
      await insertQuote('q-1');
      // Parked lifecycle gate: refreshStatuses stays in flight so the ONLY
      // repo.page caller is the page's own window load  the failure
      // surface cannot be swapped away by the silent refresh.
      final gate = Completer<Map<String, String>>();
      transport.onFetch = (_) => gate.future;

      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();

      final repo = sl<QuoteRepository>() as _FlakyQuoteRepository;
      expect(repo.pageCalls, 1);
      expect(find.byType(AdawyErrorRetryRow), findsOneWidget);
      expect(find.text(str.commonErrorTitle), findsOneWidget);
      expect(find.text(str.commonRetry), findsOneWidget);

      await t.tap(find.text(str.commonRetry));
      await t.pumpAndSettle();

      expect(repo.pageCalls, 2);
      expect(find.byType(AdawyErrorRetryRow), findsNothing);
      expect(find.text('q-1'), findsOneWidget);
    },
  );

  testWidgets('empty history renders EmptyState; CTA navigates /home', (
    t,
  ) async {
    // No quotes: the lifecycle refresh skips the transport and the window
    // load returns an empty page  the R2 empty state is the body.
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    expect(find.byType(AdawyEmptyState), findsOneWidget);
    expect(find.text(str.shopQuotesEmpty), findsOneWidget);
    expect(find.text(str.commonEmptyCta), findsOneWidget);

    await t.tap(find.text(str.commonEmptyCta));
    await t.pumpAndSettle();

    expect(find.text('HOME-PROBE'), findsOneWidget);
  });

  testWidgets('filtered-empty variant renders EmptyState without a CTA', (
    t,
  ) async {
    await insertQuote('q-1');
    final gate = Completer<Map<String, String>>();
    transport.onFetch = (_) => gate.future;
    // Consume the scripted FIRST-call failure  this test rides the success
    // path (the failure surface has its own test above).
    try {
      await (sl<QuoteRepository>() as _FlakyQuoteRepository).page(limit: 1);
    } catch (_) {}

    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();
    expect(find.text('q-1'), findsOneWidget);

    // B11-9: the filter commits after the 250ms debounce.
    await t.enterText(find.byType(TextField), 'zzzz-no-match');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();

    expect(find.byType(AdawyEmptyState), findsOneWidget);
    expect(find.text(str.shopNoResults), findsOneWidget);
    // The filtered-empty adoption is title+icon only  no CTA.
    expect(
      find.descendant(
        of: find.byType(AdawyEmptyState),
        matching: find.byType(FilledButton),
      ),
      findsNothing,
    );
  });
}

/// Fails the FIRST windowed page read, then delegates to the real repo —
/// the harness behind "retry re-fires the load".
class _FlakyQuoteRepository extends QuoteRepository {
  _FlakyQuoteRepository({required super.db, required super.company});

  int pageCalls = 0;

  @override
  Future<List<Quote>> page({
    required int limit,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async {
    pageCalls++;
    if (pageCalls == 1) throw StateError('history window sealed');
    return super.page(
      limit: limit,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }
}
