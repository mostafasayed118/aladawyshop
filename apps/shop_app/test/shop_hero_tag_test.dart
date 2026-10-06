import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// R3 test session: the `shop-product-<code>` Hero tag must exist at BOTH
/// flight ends — the shelf card (start) and the detail page's photo (end) —
/// so the card image flies into place (and the R3 rule holds: the flight is
/// image-only; tap/pinch wrappers stay outside the Hero).
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<ProductRepository>(
      ProductRepository(db: db, company: supplies),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  testWidgets('hero flight: card tag == detail tag == shop-product-<code>', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final cart = CartCubit();
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (_, _, child) => MultiBlocProvider(
            providers: [
              BlocProvider.value(value: cart),
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider(create: (_) => _makeSync(db, supplies)),
              // NOTIF N-UI harness patch: the catalog bell's provider.
              BlocProvider.value(value: silentCubitWithOwnDb()),
            ],
            child: child,
          ),
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const ShopCatalogPage()),
            GoRoute(
              path: '/home/product/:code',
              builder: (_, s) =>
                  ProductDetailPage(code: s.pathParameters['code']!),
            ),
          ],
        ),
      ],
    );
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
    await t.pumpAndSettle();

    // FLIGHT START: the tapped card's Hero (scoped to the card holding the
    // product name — the shelf renders many cards, each with its own hero).
    final card = find.ancestor(
      of: find.text('كيس زيبر مكسرات'),
      matching: find.byType(ProductCard),
    );
    final startTag =
        t
                .widget<Hero>(
                  find.descendant(of: card, matching: find.byType(Hero)),
                )
                .tag
            as String;
    expect(startTag, 'shop-product-136');

    await t.tap(find.text('كيس زيبر مكسرات').first);
    await t.pumpAndSettle();
    expect(find.byType(ProductDetailPage), findsOneWidget);

    // FLIGHT END: the detail page's image hero carries the SAME tag.
    final endTag =
        t
                .widget<Hero>(
                  find.descendant(
                    of: find.byType(ProductDetailPage),
                    matching: find.byType(Hero),
                  ),
                )
                .tag
            as String;
    expect(endTag, 'shop-product-136');
    expect(endTag, startTag);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer
    // (catalog_page_test lesson: skip this and a timer pends forever).
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('R3 regression: the flight is IMAGE-ONLY — animate/pinch '
      'wrappers stay OUTSIDE the Hero', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final cart = CartCubit();
    final router = GoRouter(
      initialLocation: '/home/product/136',
      routes: [
        ShellRoute(
          builder: (_, _, child) => MultiBlocProvider(
            providers: [
              BlocProvider.value(value: cart),
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider(create: (_) => _makeSync(db, supplies)),
              // NOTIF N-UI harness patch: the catalog bell's provider.
              BlocProvider.value(value: silentCubitWithOwnDb()),
            ],
            child: child,
          ),
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const ShopCatalogPage()),
            GoRoute(
              path: '/home/product/:code',
              builder: (_, s) =>
                  ProductDetailPage(code: s.pathParameters['code']!),
            ),
          ],
        ),
      ],
    );
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(ProductDetailPage), findsOneWidget);

    final heroFinder = find.descendant(
      of: find.byType(ProductDetailPage),
      matching: find.byType(Hero),
    );
    expect(heroFinder, findsOneWidget);

    // INSIDE the flight: the image alone (clip + product image).
    expect(
      find.descendant(of: heroFinder, matching: find.byType(AdawyProductImage)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: heroFinder, matching: find.byType(InteractiveViewer)),
      findsNothing,
    );
    expect(
      find.descendant(of: heroFinder, matching: find.byType(GestureDetector)),
      findsNothing,
    );

    // OUTSIDE the flight: pinch + tap wrappers wrap the Hero, never the
    // reverse (a gesture wrapper inside the flight would scale the whole
    // flight subtree).
    expect(
      find.ancestor(of: heroFinder, matching: find.byType(InteractiveViewer)),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: heroFinder, matching: find.byType(GestureDetector)),
      findsAtLeastNWidgets(1),
    );

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });
}

SyncCubit _makeSync(AppDatabase db, CompanyConfig supplies) {
  final outbox = OutboxService(db: db, company: supplies);
  return SyncCubit(
    push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
    pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
    quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
    quotesApply: (_) async {},
    outbox: outbox,
    connectivity: ManualConnectivity(),
    productsApply: (_) async {},
  );
}
