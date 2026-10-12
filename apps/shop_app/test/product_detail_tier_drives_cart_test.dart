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
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/pricing.dart';

/// E-4 opt 1: the detail page's tier boxes DRIVE the GLOBAL CatalogCubit
/// tier — picking a tier on the detail page must reprice the CART. Item 229
/// is a real choice-shape row (retail 40 > wholesale 38, min_qty 24): after
/// the wholesale pick, add-to-cart lands on /home/quote with the line priced
/// at the WHOLESALE math (38 × 24 = 912); the retail default stays 960.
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

  /// Providers sit ABOVE the router — the real tree's shape (the shell
  /// provides CatalogCubit + CartCubit above every branch route), so the
  /// detail page and the quote page share ONE cubit instance.
  Widget harness() => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => CatalogCubit(repo: sl<ProductRepository>())..load(),
      ),
      BlocProvider.value(value: CartCubit(products: sl<ProductRepository>())),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/home/product/229',
        routes: [
          GoRoute(
            path: '/home/product/:code',
            builder: (_, s) =>
                ProductDetailPage(code: s.pathParameters['code']!),
          ),
          GoRoute(path: '/home/quote', builder: (_, _) => const QuotePage()),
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

  /// Bounded 20ms pumps — no pumpAndSettle near animations/timers.
  Future<void> pumpUntilLoaded(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      if (find.text(str.addToQuote).evaluate().isNotEmpty) return;
      await t.pump(const Duration(milliseconds: 20));
    }
    fail('the detail page never finished loading');
  }

  Future<void> pumpUntilQuote(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 20));
      if (find.byType(QuotePage).evaluate().isNotEmpty) return;
    }
    fail('the quote page never appeared after add-to-cart');
  }

  /// The covered detail page (still built under the pushed quote route)
  /// shows its own money too  every finder is scoped to [QuotePage].
  Finder inQuote(Finder matcher) =>
      find.descendant(of: find.byType(QuotePage), matching: matcher);

  testWidgets('the wholesale tier pick reprices the quote readout (912)', (
    t,
  ) async {
    // TALL surface: the detail ListView is lazy — the tier boxes + CTA sit
    // below the fold at the default viewport (house lesson).
    await t.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(harness());
    await pumpUntilLoaded(t);

    // The pick drives the GLOBAL tier (E-4 opt 1).
    await t.tap(find.text(str.wholesale));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }

    // Add to cart — the CTA pushes /home/quote (line qty = min 24).
    await t.tap(find.text(str.addToQuote));
    await pumpUntilQuote(t);

    // The quote page reads the GLOBAL tier: line total 38 × 24 = 912, and
    // the retail total is gone.
    expect(inQuote(find.text(formatMoney(38 * 24))), findsOneWidget);
    expect(inQuote(find.text(formatMoney(40 * 24))), findsNothing);
    // The footer's payable carries the same global-tier math.
    expect(
      inQuote(find.text('${formatMoney(38 * 24)} ${str.egp}')),
      findsOneWidget,
    );

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
  });

  testWidgets('retail default path: the quote readout stays retail (960)', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(harness());
    await pumpUntilLoaded(t);

    // NO tier pick — the global tier stays retail; straight to the cart.
    await t.tap(find.text(str.addToQuote));
    await pumpUntilQuote(t);

    expect(inQuote(find.text(formatMoney(40 * 24))), findsOneWidget);
    expect(inQuote(find.text(formatMoney(38 * 24))), findsNothing);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
  });
}
