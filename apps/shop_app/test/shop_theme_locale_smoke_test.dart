import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_ui/adawy_ui.dart';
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
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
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

/// CATALOG-UX round 5: EN + DARK smoke — the money pages render under the
/// English locale and the dark theme with zero overflows (the RenderFlex
/// overflow throws in the test framework; pumpAndSettle + a scroll pass IS
/// the gate). Mirrors the pack_app phase-6 smoke test's purpose.
void main() {
  late AppDatabase db;

  const sweepViewports = [
    Size(390, 844), // iPhone-ish
    Size(810, 1080), // tablet band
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
              // CATALOG-UX round 7: the detail bottom bar now BlocBuilders
              // the cart (the in-cart hint) — eager, not tap-time.
              BlocProvider(
                create: (_) => CartCubit(products: sl<ProductRepository>()),
              ),
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              // NOTIF N-UI harness patch: the catalog/history bell's provider.
              BlocProvider.value(value: silentCubit(db)),
            ],
            child: child,
          ),
        ),
      ],
    ),
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('en'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );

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

  testWidgets('EN + dark: catalog page renders clean', (t) async {
    final sync = SyncCubit(
      push: SyncEngine(
        outbox: sl<OutboxService>(),
        transport: FakePushTransport(),
      ),
      pull: PullEngine(
        outbox: sl<OutboxService>(),
        transport: FakePullTransport(),
      ),
      quotesPull: PullEngine(
        outbox: sl<OutboxService>(),
        transport: FakePullTransport(),
      ),
      quotesApply: (_) async {},
      outbox: sl<OutboxService>(),
      connectivity: ManualConnectivity(),
      productsApply: (_) async {},
      writeDebounce: const Duration(milliseconds: 1),
    );

    await sweepSizes(
      t,
      () => MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => CartCubit(products: sl<ProductRepository>()),
          ),
          BlocProvider.value(value: sync),
        ],
        child: const ShopCatalogPage(),
      ),
    );
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('EN + dark: detail page renders clean', (t) async {
    await sweepSizes(t, () => const ProductDetailPage(code: '229'));
    expect(find.byType(ProductDetailPage), findsNothing); // unmounted clean
  });

  testWidgets('EN + dark: quote page renders clean', (t) async {
    final products = sl<ProductRepository>();
    final cart = CartCubit(quotes: sl<QuoteService>())
      ..addQty((await products.byCode('229'))!, 24)
      ..addQty((await products.byCode('59'))!, 20);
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
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('EN + dark: receipt + history render clean', (t) async {
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p59 = (await sl<ProductRepository>().byCode('59'))!;
    await sl<QuoteService>().submitQuote(
      lines: [
        CartLine(product: p229, qty: 24),
        CartLine(product: p59, qty: 20),
      ],
      wholesale: false,
    );

    await sweepSizes(t, () => QuoteReceiptPage(quoteId: p229.id));
    await sweepSizes(t, QuotesHistoryPage.new);
  });
}
