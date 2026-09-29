import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/db/app_database.dart';
import 'package:shop_app/db/repositories.dart';
import 'package:shop_app/db/seed.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shop/cart_cubit.dart';
import 'package:shop_app/shop/catalog_cubit.dart';
import 'package:shop_app/shop/quote_page.dart';
import 'package:shop_app/shop/quote_service.dart';

/// T9 gate (UI): prefilled cart → send → localized confirmation + cleared cart.
void main() {
  late AppDatabase db;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<SyncSchemaDb>(db);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
        () => ProductRepository(db: sl(), company: sl()));
    sl.registerLazySingleton<QuoteRepository>(
        () => QuoteRepository(db: sl(), company: sl()));
    sl.registerLazySingleton<QuoteItemRepository>(
        () => QuoteItemRepository(db: sl(), company: sl()));
    sl.registerLazySingleton<OutboxService>(() => OutboxService(db: sl(), company: sl()));
    sl.registerLazySingleton<QuoteService>(() => QuoteService(
          quotes: sl(),
          items: sl(),
          products: sl(),
          outbox: sl(),
          company: sl(),
        ));
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  testWidgets('send succeeds: quoteSent + empty cart', (t) async {
    final products = sl<ProductRepository>();
    final cart = CartCubit()
      ..add((await products.byCode('229'))!)
      ..add((await products.byCode('229'))!);
    final catalog = CatalogCubit(repo: products)..load();

    await t.pumpWidget(MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/quote',
        routes: [
          GoRoute(
            path: '/quote',
            builder: (_, _) => MultiBlocProvider(
              providers: [
                BlocProvider.value(value: cart),
                BlocProvider.value(value: catalog),
              ],
              child: const QuotePage(),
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
    ));
    await t.pumpAndSettle();

    expect(find.textContaining('بكرة لاصق'), findsOneWidget);
    expect(find.textContaining('96'), findsOneWidget); // 2 × 48 retail

    await t.tap(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();

    expect(find.textContaining('اترسل!'), findsOneWidget);
    expect(find.textContaining('فاضي'), findsOneWidget);
    expect(cart.state.lines, isEmpty);
    expect((await sl<QuoteRepository>().all()).length, 1);
  });
}
