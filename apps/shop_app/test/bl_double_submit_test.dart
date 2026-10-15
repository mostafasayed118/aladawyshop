import 'package:adawy_core/adawy_core.dart';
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
import 'package:shop_app/features/quote/presentation/pages/checkout_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/rating/review_prompter.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/egypt_governorates.dart';
import 'fakes.dart';

/// BL-WAVE F3 pins (additive): double-submit entry guards.
/// quote_page `_send` + checkout `_placeOrder` both start with
/// `if (_sending) return;` — a second tap mid-flight no-ops.
class _NoopPrompter implements ReviewPrompter {
  @override
  Future<void> requestReview() async {}
}

void main() {
  group('BL-WAVE F3 checkout double-tap lands ONE quote', () {
    late AppDatabase db;
    late ProductRepository products;
    late QuoteService service;
    late List<Product> shelf;
    final supplies = CompanyConfig('supplies');

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, supplies);
      products = ProductRepository(db: db, company: supplies);
      shelf = await products.all();
      service = QuoteService(
        quotes: QuoteRepository(db: db, company: supplies),
        items: QuoteItemRepository(db: db, company: supplies),
        products: products,
        outbox: OutboxService(db: db, company: supplies),
        company: supplies,
      );
    });

    tearDown(() => db.close());

    Product byCode(String code) =>
        shelf.firstWhere((p) => p.code == code);

    SyncCubit buildSync() {
      final outbox = OutboxService(db: db, company: supplies);
      return SyncCubit(
        push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
        pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
        quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
        quotesApply: (_) async {},
        outbox: outbox,
        connectivity: ManualConnectivity(),
        productsApply: (_) async {},
        writeDebounce: const Duration(milliseconds: 1),
      );
    }

    Widget harness({
      required CartCubit cart,
      required CatalogCubit catalog,
      required SyncCubit sync,
    }) {
      final router = GoRouter(
        initialLocation: '/home/checkout',
        routes: [
          GoRoute(
            path: '/home/checkout',
            builder: (_, _) => MultiBlocProvider(
              providers: [
                BlocProvider.value(value: cart),
                BlocProvider.value(value: catalog),
                BlocProvider.value(value: sync),
              ],
              child: CheckoutPage(
                outboxService: OutboxService(db: db, company: supplies),
                reviewPrompter: _NoopPrompter(),
              ),
            ),
          ),
          GoRoute(
            path: '/home/thank-you',
            builder: (_, _) => const Text('THANKYOU-TARGET'),
          ),
          GoRoute(
            path: '/home/quotes/:id',
            builder: (_, _) => const Text('RECEIPT-TARGET'),
          ),
        ],
      );
      return MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      );
    }

    testWidgets('second tap mid-flight no-ops: exactly one quote row',
        (t) async {
      final cart = CartCubit(quotes: service)
        ..add(byCode('229'))
        ..setQty('229', 24);
      final catalog = CatalogCubit(repo: products)..load();
      final sync = buildSync();
      await t.pumpWidget(
        harness(cart: cart, catalog: catalog, sync: sync),
      );
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField).at(0), 'محمود');
      await t.enterText(find.byType(TextField).at(1), '01012345678');
      await t.pump(const Duration(milliseconds: 20));
      await t.ensureVisible(find.byType(DropdownButton<int>));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byType(DropdownButton<int>));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.text(kEgyptGovernorates[1].ar));
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField).at(2), '١٥ شارع التحرير');
      await t.pump(const Duration(milliseconds: 20));
      await t.ensureVisible(find.byType(FilledButton));
      await t.pump(const Duration(milliseconds: 200));
      // Two taps in quick succession: the guard drops the second.
      await t.tap(find.byType(FilledButton));
      await t.pump(const Duration(milliseconds: 20));
      if (find.byType(FilledButton).evaluate().isNotEmpty) {
        await t.tap(find.byType(FilledButton));
      }
      await t.pump(const Duration(milliseconds: 200));
      await t.pump(const Duration(milliseconds: 200));
      expect(
        await QuoteRepository(db: db, company: supplies).all(),
        hasLength(1),
      );
      await cart.close();
      await catalog.close();
      await sync.close();
      await t.pump(const Duration(milliseconds: 20));
    });
  });

  group('BL-WAVE F3 quote double-tap navigates ONCE', () {
    testWidgets('second tap no-ops: single CHECKOUT-TARGET', (t) async {
      await sl.reset();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await sl.reset();
        await db.close();
      });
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
      final products = sl<ProductRepository>();
      final cart = CartCubit(quotes: sl<QuoteService>())
        ..add((await products.byCode('229'))!)
        ..setQty('229', 24);
      addTearDown(cart.close);
      final catalog = CatalogCubit(repo: products)..load();
      addTearDown(catalog.close);
      final outbox = OutboxService(db: db, company: supplies);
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
      addTearDown(sync.close);
      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider.value(value: catalog),
                    BlocProvider.value(value: sync),
                  ],
                  child: const QuotePage(),
                ),
              ),
              GoRoute(
                path: '/home/checkout',
                builder: (_, _) => const Text('CHECKOUT-TARGET'),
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
        ),
      );
      await t.pump(const Duration(milliseconds: 200));
      await t.ensureVisible(find.text('أرسل الطلب (بدون دفع)'));
      await t.pump(const Duration(milliseconds: 20));
      await t.tap(find.text('أرسل الطلب (بدون دفع)'));
      await t.pump(const Duration(milliseconds: 20));
      // Second tap mid-flight: guard/navigation idempotence, still one.
      if (find.text('أرسل الطلب (بدون دفع)').evaluate().isNotEmpty) {
        await t.tap(find.text('أرسل الطلب (بدون دفع)'));
      }
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('CHECKOUT-TARGET'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 20));
    });
  });
}
