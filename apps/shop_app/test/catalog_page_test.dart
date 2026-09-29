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
import 'package:shop_app/shop/catalog_page.dart';
import 'package:shop_app/shop/product_detail_page.dart';
import 'package:shop_app/shop/quote_page.dart';

/// T8 gate: catalog widget test — grid renders, chip filters, search filters,
/// wholesale toggle reprices instantly, card tap `push`es detail (Back pops).
void main() {
  late AppDatabase db;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<ProductRepository>(
        ProductRepository(db: db, company: supplies));
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget catalogHarness(CatalogCubit cubit, CartCubit cart) => MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cart),
            BlocProvider.value(value: cubit),
          ],
          child: const ShopCatalogPage(),
        ),
      );

  testWidgets('grid renders, chip + search filter, switch reprices', (t) async {
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(catalogHarness(cubit, CartCubit()));
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
    expect(find.text('أعواد شيش طاووك'), findsOneWidget);

    await t.tap(find.text('أكياس وتغليف'));
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
    expect(find.text('أعواد شيش طاووك'), findsNothing);

    await t.tap(find.text('الكل'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'شاليموه');
    await t.pumpAndSettle();
    expect(find.text('شاليموه سوستة'), findsOneWidget);
    expect(find.text('كيس زيبر مكسرات'), findsNothing);

    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    expect(find.textContaining('245 ج.م'), findsNothing);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.textContaining('245 ج.م'), findsOneWidget);
  });

  testWidgets('card tap pushes detail, Back pops to grid', (t) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (_, _, child) => MultiBlocProvider(
            providers: [
              BlocProvider(create: (_) => CartCubit()),
              BlocProvider(
                  create: (_) =>
                      CatalogCubit(repo: sl<ProductRepository>())..load()),
            ],
            child: child,
          ),
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const ShopCatalogPage()),
            GoRoute(path: '/home/quote', builder: (_, _) => const QuotePage()),
            GoRoute(
              path: '/home/product/:code',
              builder: (_, s) => ProductDetailPage(code: s.pathParameters['code']!),
            ),
          ],
        ),
      ],
    );
    await t.pumpWidget(MaterialApp.router(
      routerConfig: router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ));
    await t.pumpAndSettle();

    await t.tap(find.text('كيس زيبر مكسرات'));
    await t.pumpAndSettle();
    expect(find.text('#136 • أكياس وتغليف • كيلو'), findsOneWidget);
    expect(find.text('سعر الجملة أقل ✔'), findsOneWidget);

    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    expect(find.text('أعواد شيش طاووك'), findsOneWidget);
  });
}
