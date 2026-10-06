import 'dart:convert';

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
import 'package:shop_app/features/account/presentation/pages/account_page.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/cart_page.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/routing/shop_shell.dart';

import 'notifications_test_support.dart';

/// NAV N3 smoke tests: the shop's first bottom-nav shell + the two NEW
/// branch pages (/cart, /account). The shell shape mirrors the production
/// router (StatefulShellRoute.indexedStack + [ShopShell]); branch bodies are
/// markers except the pages under test — the pageShell precedent (no full
/// DI: the production router's builders resolve sl, tests inject fakes).
void main() {
  late AppDatabase db;
  late ProductRepository products;
  late CartCubit cart;
  late CompanyConfig supplies;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
      () => ProductRepository(db: sl(), company: sl()),
    );
    products = sl<ProductRepository>();
    cart = CartCubit(products: products);
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  /// Minimal production-shaped shell: the REAL [ShopShell] over an
  /// indexedStack; branch 0 = markers, branches 1/3 = the real pages.
  Widget navShell({ShopSessionReader? sessionReader}) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => MultiBlocProvider(
            providers: [
              BlocProvider.value(value: cart),
              BlocProvider.value(
                value: CatalogCubit(repo: sl<ProductRepository>()),
              ),
              // NOTIF N-UI harness patch (disclosed): the tab pages'
              // AppBar bell needs the NotificationsCubit provider.
              BlocProvider.value(value: silentCubitWithOwnDb()),
              // SYNC-RELOCATED harness patch (disclosed, same pattern):
              // the Account page's SyncBanner needs the SyncCubit
              // provider (shares the singleton-stream state sources).
              BlocProvider.value(value: silentSyncCubit(db, supplies)),
            ],
            child: ShopShell(shell: shell),
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/home',
                  builder: (_, _) => const Scaffold(body: Text('STORE-MARKER')),
                ),
                GoRoute(
                  path: '/home/quote',
                  builder: (_, _) => const Scaffold(body: Text('QUOTE-MARKER')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/cart', builder: (_, _) => const CartPage()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/invoices',
                  builder: (_, _) =>
                      const Scaffold(body: Text('INVOICES-MARKER')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/account',
                  builder: (_, _) => AccountPage(sessionReader: sessionReader),
                ),
              ],
            ),
          ],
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

  /// Offline JWT shape (header.payload.signature) carrying an email claim.
  String jwtWithEmail(String email) {
    final payload = base64Url
        .encode(utf8.encode('{"email":"$email","sub":"u1"}'))
        .replaceAll('=', '');
    return 'h.$payload.s';
  }

  Future<void> tapDestination(WidgetTester t, IconData icon) async {
    await t.tap(find.byIcon(icon));
    await t.pumpAndSettle();
  }

  testWidgets('shell renders 4 destinations + live badge, branches switch', (
    t,
  ) async {
    cart
      ..add((await products.byCode('229'))!)
      ..add((await products.byCode('59'))!);
    await t.pumpWidget(navShell());
    await t.pumpAndSettle();

    expect(find.text('STORE-MARKER'), findsOneWidget);
    // Destinations are config objects (not widgets) — assert via their
    // Tooltip wrappers (one per destination, always built).
    expect(find.byTooltip(strTest('ar').shopNavStore), findsOneWidget);
    expect(find.byTooltip(strTest('ar').shopNavCart), findsOneWidget);
    expect(find.byTooltip(strTest('ar').shopNavInvoices), findsOneWidget);
    expect(find.byTooltip(strTest('ar').shopNavAccount), findsOneWidget);
    // Badge = the distinct line count, live from CartCubit.
    expect(find.text('2'), findsOneWidget);

    await tapDestination(t, Icons.shopping_bag_outlined);
    expect(find.byType(CartPage), findsOneWidget);

    await tapDestination(t, Icons.receipt_long_outlined);
    expect(find.text('INVOICES-MARKER'), findsOneWidget);

    await tapDestination(t, Icons.storefront_outlined);
    expect(find.text('STORE-MARKER'), findsOneWidget);

    await tapDestination(t, Icons.person_outline_rounded);
    expect(find.byType(AccountPage), findsOneWidget);
  });

  testWidgets('badge hidden when the bag is empty and live-updates on add', (
    t,
  ) async {
    await t.pumpWidget(navShell());
    await t.pumpAndSettle();

    expect(find.text('STORE-MARKER'), findsOneWidget);
    expect(find.text('1'), findsNothing);
    expect(find.text('0'), findsNothing); // badge never renders as 0

    cart.add((await products.byCode('229'))!);
    await t.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('cart page: lines + steppers + total + CTA to the quote flow', (
    t,
  ) async {
    cart
      ..add((await products.byCode('229'))!)
      ..add((await products.byCode('59'))!);
    await t.pumpWidget(navShell());
    await t.pumpAndSettle();

    await tapDestination(t, Icons.shopping_bag_outlined);
    // Both bag lines render (store-code subtitle lines).
    expect(find.textContaining('#229'), findsOneWidget);
    expect(find.textContaining('#59'), findsOneWidget);
    expect(find.byIcon(Icons.add_circle_outline_rounded), findsNWidgets(2));
    expect(find.text(strTest('ar').total), findsOneWidget);

    // Qty stepper round-trip: 1 → 2.
    await t.tap(find.byIcon(Icons.add_circle_outline_rounded).first);
    await t.pumpAndSettle();
    expect(find.text('2'), findsWidgets);

    // The ONE CTA hands over to the existing quote flow.
    await t.ensureVisible(find.text(strTest('ar').quoteSend));
    await t.tap(find.text(strTest('ar').quoteSend));
    await t.pumpAndSettle();
    expect(find.text('QUOTE-MARKER'), findsOneWidget);
  });

  testWidgets('cart page: empty bag shows the empty state + way back', (
    t,
  ) async {
    await t.pumpWidget(navShell());
    await t.pumpAndSettle();

    await tapDestination(t, Icons.shopping_bag_outlined);
    expect(find.text(strTest('ar').quoteEmpty), findsOneWidget);
    await t.tap(find.text(strTest('ar').shopNavStore));
    await t.pumpAndSettle();
    expect(find.text('STORE-MARKER'), findsOneWidget);
  });

  testWidgets('account page: login CTA when signed out', (t) async {
    await t.pumpWidget(
      navShell(sessionReader: () async => (supabase: false, token: null)),
    );
    await t.pumpAndSettle();

    await tapDestination(t, Icons.person_outline_rounded);
    await t.pumpAndSettle();
    expect(find.text(strTest('ar').loginCta), findsOneWidget);
  });

  testWidgets('account page: signed-in identity shows the email', (t) async {
    await t.pumpWidget(
      navShell(
        sessionReader: () async =>
            (supabase: true, token: jwtWithEmail('worker@adawy.com')),
      ),
    );
    await t.pumpAndSettle();

    await tapDestination(t, Icons.person_outline_rounded);
    await t.pumpAndSettle();
    expect(find.text('worker@adawy.com'), findsOneWidget);
  });
}

/// AppStrings helper (locale-aware expectations mirror the frozen suites).
AppStrings strTest(String locale) => AppStrings(locale);
