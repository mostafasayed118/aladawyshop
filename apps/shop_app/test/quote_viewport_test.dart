import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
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
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// CATALOG-UX round 3: viewport sweep  the money pages (quote, receipt,
/// history) render with zero overflows at the real phone sizes (390, 430)
/// and the 810 tablet band. A RenderFlex overflow throws in the test
/// framework, so "pumpAndSettle survives + a full scroll pass" IS the gate.
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

  const sweepViewports = [
    Size(375, 812), // small phone (RESPONSIVE_STANDARD matrix)
    Size(390, 844), // iPhone-ish
    Size(430, 932), // large Android
    Size(810, 1080), // tablet portrait / landscape band
    Size(1080, 810), // tablet landscape (RESPONSIVE_STANDARD)
    Size(1440, 900), // desktop / wide content-cap tier
  ];

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<SyncSchemaDb>(db);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
      () => ProductRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteRepository>(
      () => QuoteRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteItemRepository>(
      () => QuoteItemRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<OutboxService>(
      () => OutboxService(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteService>(
      () => QuoteService(
        quotes: sl(),
        items: sl(),
        products: sl(),
        outbox: sl(),
        company: sl(),
      ),
    );
    // History's initState read-back: token seam returns null → silent skip.
    sl.registerLazySingleton<QuoteLifecycleService>(
      () => QuoteLifecycleService(
        quotes: sl(),
        transport: FakeQuoteLifecycleTransport(),
        resolveToken: () async => null,
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget pageShell(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/p',
      routes: [
        GoRoute(
          path: '/p',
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

  /// A drag in SCREEN coordinates  works on every page regardless of which
  /// scrollable type it uses (ListView vs CustomScrollView).
  Future<void> sweepScroll(WidgetTester t) async {
    await t.dragFrom(const Offset(200, 500), const Offset(0, -2500));
    await t.pumpAndSettle();
    await t.dragFrom(const Offset(200, 500), const Offset(0, -2500));
    await t.pumpAndSettle();
    await t.dragFrom(const Offset(200, 500), const Offset(0, 3000));
    await t.pumpAndSettle();
  }

  Future<void> sweepSizes(WidgetTester t, Widget Function() page) async {
    for (final size in sweepViewports) {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(pageShell(page()));
      await t.pumpAndSettle();
      await sweepScroll(t);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    }
  }

  testWidgets('quote page: no overflow at 375/390/430/810/1080/1440', (
    t,
  ) async {
    final products = sl<ProductRepository>();
    final cart = CartCubit(quotes: sl<QuoteService>())
      ..add((await products.byCode('229'))!)
      ..setQty('229', 24);
    final catalog = CatalogCubit(repo: products)..load();
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: ManualConnectivity(),
      productsApply: (_) async {},
      writeDebounce: const Duration(milliseconds: 1),
    );

    await sweepSizes(
      t,
      () => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cart),
          BlocProvider.value(value: catalog),
          BlocProvider.value(value: sync),
        ],
        child: const QuotePage(),
      ),
    );
    expect(find.text(str.quoteTitle), findsNothing); // pages unmounted clean
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('receipt page: no overflow at 375/390/430/810/1080/1440', (
    t,
  ) async {
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p59 = (await sl<ProductRepository>().byCode('59'))!;
    final id = await sl<QuoteService>().submitQuote(
      lines: [
        CartLine(product: p229, qty: 24),
        CartLine(product: p59, qty: 20),
      ],
      wholesale: false,
    );

    await sweepSizes(t, () => QuoteReceiptPage(quoteId: id));
    expect(find.textContaining('1560'), findsNothing); // unmounted clean
  });

  testWidgets('history page: no overflow at 375/390/430/810/1080/1440', (
    t,
  ) async {
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p198 = (await sl<ProductRepository>().byCode('198'))!;
    await sl<QuoteService>().submitQuote(
      lines: [CartLine(product: p229, qty: 24)],
      wholesale: false,
    );
    await sl<QuoteService>().submitQuote(
      lines: [CartLine(product: p198, qty: 10)],
      wholesale: false,
    );

    await sweepSizes(t, QuotesHistoryPage.new);
    expect(find.byType(QuotesHistoryPage), findsNothing);
  });
}
