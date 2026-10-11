import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/drift.dart' hide Column, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// Q-FIX-15 (shop bug-hunt SYNC wave): the CSV export builds off the UI
/// isolate (compute seam, the quote_pdf.dart house precedent)  this file
/// pins that the export FLOW still completes and surfaces the failure
/// snackbar through the seam (runAsync: the isolate's result port needs
/// real async). Additive file  frozen tests untouched.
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
    // The history page's initState refresh: token seam returns null (skip).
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

  /// path_provider mocked to a null reply (round-8 lesson): the share
  /// helper catches -> false -> the failure snackbar is assertable.
  void mockPathProviderNull() {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  testWidgets('Q-FIX-15: the export flow completes under the compute seam', (
    t,
  ) async {
    final p = (await sl<ProductRepository>().byCode('229'))!;
    await sl<QuoteService>().submitQuote(
      lines: [CartLine(product: p, qty: 24)],
      wholesale: false,
    );
    mockPathProviderNull();

    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    await t.tap(find.byTooltip(str.exportCsv));
    await t.pumpAndSettle();
    // Bounded real-time poll (<=2s + settles), the PDF-share precedent 
    // the compute seam's result port needs real async to land.
    for (
      var i = 0;
      i < 40 && find.text(str.exportCsvFail).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
    }
    expect(find.text(str.exportCsvFail), findsOneWidget);
  });

  testWidgets('Q-FIX-15: a multi-row history still exports through the seam', (
    t,
  ) async {
    // 30 direct rows  the seam's isolate hop must not drop or wedge on a
    // real page; the failure path (mocked channel) still surfaces.
    final supplies = sl<CompanyConfig>();
    await db.batch((b) {
      for (var i = 0; i < 30; i++) {
        b.insert(
          db.quotes,
          QuotesCompanion.insert(
            id: 'srv-bulk-$i',
            companyId: supplies.companyId,
            createdAt: 1700000000000 + i,
            status: Value('sent'),
          ),
        );
      }
    });
    mockPathProviderNull();

    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    await t.tap(find.byTooltip(str.exportCsv));
    await t.pumpAndSettle();
    for (
      var i = 0;
      i < 40 && find.text(str.exportCsvFail).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
    }
    expect(find.text(str.exportCsvFail), findsOneWidget);
  });
}
