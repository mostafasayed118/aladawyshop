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
import 'package:shop_app/features/catalog/presentation/pages/scan_page.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/injection.dart';

/// FIX-WAVE E-2: the camera re-reports the same code on every capture while
/// the box is held steady — without a cooldown one scan became duplicate
/// cart adds. The page dedupes the SAME code within ~800 ms (different
/// codes and deliberate manual entry always land).
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
      () => ProductRepository(db: sl(), company: sl()),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget harness() => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/scan',
      routes: [
        GoRoute(
          path: '/scan',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider(
                create: (_) => CartCubit(products: sl<ProductRepository>()),
              ),
            ],
            child: ScanPage(
              // The fake delivers the SAME code twice in quick succession —
              // exactly what a steady-handed camera capture does.
              scannerBuilder: (onCode) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    onPressed: () {
                      onCode('229');
                      onCode('229');
                    },
                    child: const Text('FAKE-DECODE-TWICE'),
                  ),
                ],
              ),
            ),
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

  testWidgets('the same code twice in quick succession adds exactly once', (
    t,
  ) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    await t.tap(find.text('FAKE-DECODE-TWICE'));
    await t.pumpAndSettle();

    // 229 (بكرة لاصق كريستال ١٥٠ متر) floors at 24 — ONE line, ONE add.
    final cart = BlocProvider.of<CartCubit>(t.element(find.byType(ScanPage)));
    expect(cart.state.lines, hasLength(1));
    expect(cart.state.lines.single.product.code, '229');
    expect(cart.state.lines.single.qty, 24);
    expect(
      find.text(str.scanAdded('بكرة لاصق كريستال ١٥٠ متر', 24)),
      findsOneWidget,
    );
  });
}
