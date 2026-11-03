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
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/services/quote_csv.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// E4-PERLINE (COMMIT 4) mixed-presentation gates: a quote whose resolved
/// item tiers DISAGREE renders the tierMixed pill + the snapshotSum total
/// (receipt pill/totals + per-line tags, history pill/total, CSV machine
/// tokens). An all-null LEGACY quote keeps the inference fallback untouched.
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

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

  Widget wrap(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider(
                create: (_) => CartCubit(products: sl<ProductRepository>()),
              ),
              BlocProvider.value(value: silentCubitWithOwnDb()),
            ],
            child: child,
          ),
        ),
        GoRoute(
          path: '/home/quote',
          builder: (_, _) => const Scaffold(body: Text('QUOTE-TARGET')),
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

  /// MIXED: '229' ×24 stamped WHOLESALE (24 × 38 = 912) + '59' ×20 stamped
  /// RETAIL (20 × 30 = 600)  snapshotSum = 1,512 (stored totals say
  /// retail 1,560 / wholesale 1,472 — NEITHER is the mixed payable).
  Future<String> submitMixed() async {
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p59 = (await sl<ProductRepository>().byCode('59'))!;
    return sl<QuoteService>().submitQuote(
      lines: [
        CartLine(product: p229, qty: 24, tier: QuoteTier.wholesale),
        CartLine(product: p59, qty: 20, tier: QuoteTier.retail),
      ],
      wholesale: false,
    );
  }

  /// LEGACY: both lines UNSTAMPED  the quote default (retail) prices every
  /// line; the inference fallback (snapshotSum 1,560 == totalRetail) decides.
  Future<String> submitLegacy() async {
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p59 = (await sl<ProductRepository>().byCode('59'))!;
    return sl<QuoteService>().submitQuote(
      lines: [
        CartLine(product: p229, qty: 24),
        CartLine(product: p59, qty: 20),
      ],
      wholesale: false,
    );
  }

  group('E4-PERLINE: CSV (machine tokens)', () {
    test('mixed quote: tier cell mixed + total = snapshotSum', () async {
      await submitMixed();
      final supplies = CompanyConfig('supplies');
      final csv = buildQuotesCsv(
        quotes: await QuoteRepository(db: db, company: supplies).all(),
        items: await QuoteItemRepository(db: db, company: supplies).all(),
        products: {
          for (final p in await ProductRepository(
            db: db,
            company: supplies,
          ).all())
            p.id: p,
        },
      );
      final row = csv.trim().split('\n')[1];
      expect(row, contains(',mixed,'));
      expect(row, contains('1512')); // 24×38 + 20×30 = 1512.0 raw toString
      expect(row, isNot(contains(',retail,')));
      expect(row, isNot(contains(',wholesale,')));
    });

    test('legacy all-null quote: inference fallback untouched', () async {
      await submitLegacy();
      final supplies = CompanyConfig('supplies');
      final csv = buildQuotesCsv(
        quotes: await QuoteRepository(db: db, company: supplies).all(),
        items: await QuoteItemRepository(db: db, company: supplies).all(),
        products: {
          for (final p in await ProductRepository(
            db: db,
            company: supplies,
          ).all())
            p.id: p,
        },
      );
      final row = csv.trim().split('\n')[1];
      expect(row, contains(',retail,')); // inference: sum 1560 == totalRetail
      expect(row, contains('1560'));
      expect(row, isNot(contains(',mixed,')));
    });
  });

  group('E4-PERLINE: receipt presentation', () {
    testWidgets('mixed quote: tierMixed pill + snapshotSum + per-line tags', (
      t,
    ) async {
      final id = await submitMixed();
      await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();

      // The tier pill + the totals-card tag BOTH read tierMixed.
      expect(find.text(str.tierMixed), findsWidgets);
      // The payable = the per-line snapshot sum (the honest mixed total).
      expect(find.textContaining('1,512'), findsOneWidget);
      // Per-line rows carry their OWN tier tags (ONLY when mixed).
      expect(find.text(str.wholesale), findsOneWidget); // the 229 row
      expect(find.text(str.retail), findsOneWidget); // the 59 row
    });

    testWidgets('legacy quote: inference fallback, NO mixed artifacts', (
      t,
    ) async {
      final id = await submitLegacy();
      await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();

      expect(find.text(str.tierMixed), findsNothing);
      // The submitted (retail) tier's stored total renders; no snapshot-sum
      // line, no per-line tags.
      expect(find.textContaining('1,560'), findsOneWidget);
      expect(find.textContaining('1,512'), findsNothing);
      expect(find.text(str.wholesale), findsNothing);
    });
  });

  group('E4-PERLINE: history presentation', () {
    testWidgets('mixed row: tierMixed pill + snapshotSum total', (t) async {
      await submitMixed();
      // Tall viewport: all rows build without drag loops (house pattern).
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();

      expect(find.text(str.tierMixed), findsWidgets);
      expect(find.textContaining('1,512'), findsOneWidget);
    });

    testWidgets('legacy row: inference pill + stored total untouched', (
      t,
    ) async {
      await submitLegacy();
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();

      expect(find.text(str.tierMixed), findsNothing);
      expect(find.textContaining('1,560'), findsOneWidget);
    });
  });
}
