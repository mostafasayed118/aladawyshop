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
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/injection.dart';

/// FIX-WAVE C-4: the identity pinned bar's already-in-cart hint — hidden
/// while the item is absent from the cart, showing the running qty for THIS
/// product once a line lands (P-2 scoped the hint to its own BlocBuilder).
void main() {
  late AppDatabase db;
  late Product p229;
  final str = AppStrings('ar');

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<ProductRepository>(
      ProductRepository(db: db, company: supplies),
    );
    p229 = (await sl<ProductRepository>().byCode('229'))!;
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget harness(CartCubit cart) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home/product/229',
      routes: [
        GoRoute(
          path: '/home/product/:code',
          builder: (_, s) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider.value(value: cart),
            ],
            child: ProductDetailPage(code: s.pathParameters['code']!),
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

  testWidgets('absent from the cart: no hint', (t) async {
    await t.pumpWidget(harness(CartCubit(products: sl<ProductRepository>())));
    await t.pumpAndSettle();

    expect(find.text(str.cartHasItem(1)), findsNothing);
    expect(find.text(str.cartHasItem(24)), findsNothing);
  });

  testWidgets('line already in the cart: the hint shows the running qty', (
    t,
  ) async {
    final cart = CartCubit(products: sl<ProductRepository>())
      ..addQty(p229, 3);
    await t.pumpWidget(harness(cart));
    await t.pumpAndSettle();

    expect(find.text(str.cartHasItem(3)), findsOneWidget);
  });
}
