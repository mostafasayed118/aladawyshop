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
import 'package:shop_app/shared/data/pricing.dart';

/// FIX-WAVE C-3: the identity detail's tier-box selection recomputes the
/// live TOTAL (§8: mono 30 = unit price × qty at the tier). Item 229 is a
/// real choice-shape row (retail 40 > wholesale 38, min_qty 24): retail
/// total 40×24 = 960 flips to 38×24 = 912 when the wholesale box is tapped.
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<ProductRepository>(
      ProductRepository(db: db, company: CompanyConfig('supplies')),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget harness() => MaterialApp.router(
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
              BlocProvider.value(
                value: CartCubit(products: sl<ProductRepository>()),
              ),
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

  /// Wait until the loaded body built (bounded 20ms pumps  no
  /// pumpAndSettle discipline near animations).
  Future<void> pumpUntilLoaded(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      if (find.text(str.addToQuote).evaluate().isNotEmpty) return;
      await t.pump(const Duration(milliseconds: 20));
    }
    fail('the detail page never finished loading');
  }

  testWidgets('tapping the wholesale tier box reprices the TOTAL', (t) async {
    // TALL surface: the detail ListView is lazy  at the default 800x600
    // the tier boxes + TOTAL sit below the fold and never build (house
    // lesson); a 3000px viewport materializes the whole page at once.
    await t.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(harness());
    await pumpUntilLoaded(t);

    // Choice shape: both tier boxes render.
    expect(find.text(str.retail), findsOneWidget);
    expect(find.text(str.wholesale), findsOneWidget);

    // Retail default: TOTAL = 40 × 24 = 960.
    expect(find.text(formatMoney(40 * 24)), findsOneWidget);
    expect(find.text(formatMoney(38 * 24)), findsNothing);

    await t.tap(find.text(str.wholesale));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }

    // Wholesale selected: TOTAL = 38 × 24 = 912, the retail total is gone.
    expect(find.text(formatMoney(38 * 24)), findsOneWidget);
    expect(find.text(formatMoney(40 * 24)), findsNothing);

    // Back to retail  the selection is a two-way toggle.
    await t.tap(find.text(str.retail));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(find.text(formatMoney(40 * 24)), findsOneWidget);
    expect(find.text(formatMoney(38 * 24)), findsNothing);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
  });
}
