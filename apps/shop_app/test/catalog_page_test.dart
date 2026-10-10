import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/recent_searches_store.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/services/most_ordered_query.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// T8 gate: catalog widget test — grid renders, chip filters, search filters,
/// wholesale toggle reprices instantly, card tap `push`es detail (Back pops).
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
    sl.registerSingleton(ManualConnectivity());
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  SyncCubit makeSync() {
    final outbox = OutboxService(db: db, company: supplies);
    return SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: sl<ManualConnectivity>(),
      productsApply: (_) async {},
    );
  }

  Widget catalogHarness(
    CatalogCubit cubit,
    CartCubit cart,
    SyncCubit sync, {
    CoachMarkStore? coachStore,
    RecentSearchesStore? recentStore,
  }) => MaterialApp(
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
        BlocProvider.value(value: sync),
        // NOTIF N-UI harness patch (N2/N3 lesson): the AppBar bell made the
        // NotificationsCubit provider a hard harness requirement — silent
        // fake-backed cubit (badge stays 0), fake-zone born.
        BlocProvider.value(value: silentCubitWithOwnDb()),
      ],
      child: ShopCatalogPage(
        coachMarkStore: coachStore,
        recentSearchesStore: recentStore,
      ),
    ),
  );

  test('storefront title carries no hardcoded item count (AR+EN)', () {
    // The shelf size is data (seed 48, real site 53) — the title must not
    // freeze any number, in either language.
    for (final str in [const AppStrings('ar'), const AppStrings('en')]) {
      expect(
        RegExp(r'[0-9]').hasMatch(str.shopTitle),
        isFalse,
        reason: str.shopTitle,
      );
    }
  });

  test('CARD-UX strings carry both languages', () {
    const ar = AppStrings('ar');
    const en = AppStrings('en');
    expect(ar.wholesalePriceHint('242 ج.م'), 'سعر الجملة: 242 ج.م');
    expect(en.wholesalePriceHint('242 EGP'), 'Wholesale: 242 EGP');
    expect(
      ar.productSemanticLabel('كوب', '12 ج.م / باكو'),
      'كوب، 12 ج.م / باكو',
    );
    expect(
      en.productSemanticLabel('cup', '12 EGP / pack'),
      'cup, 12 EGP / pack',
    );
  });

  testWidgets('grid renders, chip + search filter, switch reprices', (t) async {
    // UX2: the chips are the MOBILE inline placement — declare the phone
    // viewport explicitly (default 800x600 = tablet band, chips in drawer).
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
    await t.pumpAndSettle();
    // AppBar title is the count-free storefront name (no frozen "53").
    expect(find.text('العدوي شوب'), findsOneWidget);
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
    expect(find.text('أعواد شيش طاووك'), findsOneWidget);
    // D1: real bundled imagery renders on the shelf cards.
    expect(find.byType(Image), findsWidgets);
    // CATALOG-UX round 2: chips carry DATA counts (sum = the full shelf).
    expect(find.text('الكل (53)'), findsOneWidget);
    // UX2: at the phone width the later chips sit beyond the horizontal
    // row's laid range — drag the row until the bags chip materializes
    // (the file's drag-loop convention for unbuilt sliver children), then
    // the count assertion + tap run against it.
    final bagsChip = find.textContaining('أكياس وتغليف (');
    for (var i = 0; i < 6 && bagsChip.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(150, 0));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(bagsChip);
    await t.pumpAndSettle();
    expect(bagsChip, findsOneWidget);

    await t.tap(bagsChip);
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
    expect(find.text('أعواد شيش طاووك'), findsNothing);

    // UX2: drag the row back — 'الكل' is the leading chip, off the laid
    // range while the row stays scrolled at the bags chip.
    final allChip = find.textContaining('الكل (');
    for (var i = 0; i < 6 && allChip.evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).first, const Offset(-150, 0));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(allChip);
    await t.pumpAndSettle();
    await t.tap(allChip);
    await t.pumpAndSettle();
    // TASK 34-P3: search is debounced 250ms — advance the fake clock first.
    await t.enterText(find.byType(TextField), 'شاليموه');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text('شاليموه سوستة'), findsOneWidget);
    expect(find.text('كيس زيبر مكسرات'), findsNothing);

    // CATALOG-UX round 7: a zero-hit query echoes back in the empty state;
    // the clear button wipes the field (and stays generic for no query).
    await t.enterText(find.byType(TextField), 'كلمة مش موجودة');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(
      find.text(const AppStrings('ar').searchNoResultsFor('كلمة مش موجودة')),
      findsOneWidget,
    );
    await t.tap(find.text(const AppStrings('ar').clearFilters));
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);

    // زيبر 136: retail 245 (real site price), wholesale tier 242 reprices
    // instantly on the toggle.
    await t.enterText(find.byType(TextField), 'زيبر');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text('245'), findsOneWidget);
    // CATALOG-UX round 2: the query highlights INSIDE the displayed name
    // (Text.rich span) — the normalized matcher hit the raw string.
    // SHOP-FLIP: the identity card renders plain Text by construction — no
    // highlight spans; highlight parity tracked as backlog, pin must flip
    // back to findsWidgets in that wave.
    expect(
      find.byWidgetPredicate((w) => w is Text && w.textSpan != null),
      findsNothing,
    );
    // Two Switches on screen (wholesale + banner connectivity): the wholesale
    // one is the only OFF switch here (banner starts online).
    final wholesaleSwitch = find.byWidgetPredicate(
      (w) => w is Switch && w.value == false,
    );
    expect(wholesaleSwitch, findsOneWidget);
    await t.tap(wholesaleSwitch);
    await t.pumpAndSettle();
    expect(find.text('242'), findsOneWidget);
    // CATALOG-UX round 2: wholesale mode speaks in SAVINGS — (245-242)/245
    // rounds to 1%.
    expect(find.text(const AppStrings('ar').savePercent(1)), findsOneWidget);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('CATALOG-UX round 8: scroll survives a detail round-trip', (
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
              BlocProvider(create: (_) => makeSync()),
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

    // The CustomScrollView's OWN Scrollable is tree-order FIRST; the chips
    // rows inside its slivers add more — never use .last/single here.
    ScrollableState gridScrollable() =>
        (find
                        .descendant(
                          of: find.byType(CustomScrollView),
                          matching: find.byType(Scrollable),
                        )
                        .evaluate()
                        .first
                    as StatefulElement)
                .state
            as ScrollableState;

    // Scroll to a below-the-fold card, then note the offset.
    await t.ensureVisible(find.text('كيس زيبر مكسرات'));
    await t.pumpAndSettle();
    final before = gridScrollable().position.pixels;
    expect(gridScrollable().position.pixels, greaterThan(0));

    // Detail round-trip: tap the card, then back.
    await t.tap(find.text('كيس زيبر مكسرات'));
    await t.pumpAndSettle();
    expect(find.byType(ProductDetailPage), findsOneWidget);
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();

    // The shelf resumes EXACTLY where the worker left it — the filter
    // listener only resets on category/sort/query changes, never on back.
    expect(gridScrollable().position.pixels, closeTo(before, 1.0));

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('CATALOG-UX round 7: search header stays pinned mid-scroll', (
    t,
  ) async {
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
    await t.pumpAndSettle();

    // Drag the shelf two viewportfuls down — the pinned search field must
    // still be onstage (skipOffstage default true would catch a scrolled-
    // away field).
    await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('CATALOG-UX round 7: committed searches persist as chips', (
    t,
  ) async {
    final store = _FakeRecentSearchesStore();
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(
      catalogHarness(cubit, CartCubit(), makeSync(), recentStore: store),
    );
    await t.pumpAndSettle();

    // A committed query joins the chips…
    await t.enterText(find.byType(TextField), 'زيبر');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text('زيبر'), findsOneWidget); // the chip
    // …and shows while the field is empty (clear via the suffix button).
    await t.tap(find.byTooltip(const AppStrings('ar').clearFilters));
    await t.pumpAndSettle();
    expect(find.text(const AppStrings('ar').recentSearches), findsOneWidget);
    expect(find.text('زيبر'), findsOneWidget);

    // Tapping the chip replays the SAME debounced path — the grid filters.
    await t.tap(find.text('زيبر'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
    'PAGING: grid starts at one page; scrolling to the bottom pulls the rest',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      // The delegate's childCount is the exact number of rows the grid will
      // ever build — independent of what the viewport happens to hold.
      int gridChildCount() {
        final grid = t.widget<SliverGrid>(find.byType(SliverGrid));
        return (grid.delegate as SliverChildBuilderDelegate).childCount!;
      }

      // Page 1 only: the grid is asked to build 20 of the 53 filtered rows —
      // the delegate's childCount is the pagination truth (the sliver only
      // materializes what the viewport + cache hold, so built-text finders
      // prove laziness, not paging).
      expect(cubit.state.shownCount, CatalogCubit.kPageSize);
      expect(gridChildCount(), CatalogCubit.kPageSize);
      expect(find.text('فوطة ماركات ألوان'), findsNothing);

      // Scroll to the bottom repeatedly until every page is pulled. Each
      // scroll-end at extentAfter==0 reveals the next 20.
      for (
        var i = 0;
        i < 12 && cubit.state.shownCount < demoSeedProductCount;
        i++
      ) {
        await t.drag(find.byType(CustomScrollView), const Offset(0, -3000));
        await t.pumpAndSettle();
      }
      expect(cubit.state.shownCount, demoSeedProductCount);
      expect(gridChildCount(), demoSeedProductCount);
      // The full shelf is in the state: former page-2 first row (code 263)
      // at index 20, the shelf tail (code 74) at the end.
      expect(cubit.state.visible[CatalogCubit.kPageSize].code, '263');
      expect(cubit.state.visible.last.code, '74');

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('card tap pushes detail, Back pops to grid', (t) async {
    // CATALOG-UX: the detail hero is a real square now — the phone viewport
    // is the shape this page is designed for; at the default 800x600 test
    // surface the price card would sit below the (lazy) fold unbuilt.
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
              BlocProvider(create: (_) => makeSync()),
              // NOTIF N-UI harness patch: the catalog bell's provider.
              BlocProvider.value(value: silentCubitWithOwnDb()),
            ],
            child: child,
          ),
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const ShopCatalogPage()),
            GoRoute(path: '/home/quote', builder: (_, _) => const QuotePage()),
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

    // Path-A cards are taller (square photo on top) — زيبر sits below the
    // fold at the default test viewport, so scroll it into view first.
    await t.ensureVisible(find.text('كيس زيبر مكسرات'));
    await t.pumpAndSettle();
    await t.tap(find.text('كيس زيبر مكسرات'));
    await t.pumpAndSettle();
    expect(find.text('#136 • أكياس وتغليف • كيلو'), findsOneWidget);
    expect(find.text('سعر الجملة أقل ✔'), findsOneWidget);
    // CARD-UX: the shelf photo flies into the detail card (shared element).
    expect(find.byType(Hero), findsWidgets);
    // CATALOG-UX: the DB description + B2B order floor render on detail
    // (زيبر: min order 3 كيلو, no multiple → no multiples suffix).
    expect(
      find.textContaining('أكياس زيبر قابلة لإعادة الغلق'),
      findsOneWidget,
    );
    expect(find.text('أقل أوردر: 3 كيلو'), findsOneWidget);
    expect(find.textContaining('بمضاعفات'), findsNothing);
    expect(find.text(const AppStrings('ar').savePercent(1)), findsOneWidget);
    // D1: the detail hero carries the real product photo.
    expect(find.byType(Image), findsWidgets);

    // CATALOG-UX round 6: tap the photo -> fullscreen viewer opens; the X
    // pops back. (First Hero in tree order = the main photo; the related
    // strip's cards each carry their own.)
    await t.tap(find.byType(Hero).first);
    await t.pumpAndSettle();
    expect(
      find.byTooltip(const AppStrings('ar').productZoomClose),
      findsOneWidget,
    );
    await t.tap(find.byTooltip(const AppStrings('ar').productZoomClose));
    await t.pumpAndSettle();
    expect(
      find.byTooltip(const AppStrings('ar').productZoomClose),
      findsNothing,
    );

    // CATALOG-UX round 3: the stepper + CTA are PINNED in the bottom bar —
    // opens at the B2B floor (3) and steps by the multiple (1), minus
    // disabled at the floor. No ensureVisible: the bar never scrolls away.
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.add_circle_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);
    await t.tap(find.byIcon(Icons.remove_circle_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);

    // CATALOG-UX round 2: share rides the OS sheet — in the test env the
    // plugin channel is absent; the page's fail-silent catch must keep the
    // app alive (no crash = pass).
    await t.tap(find.byIcon(Icons.ios_share_rounded));
    await t.pumpAndSettle();

    // CATALOG-UX round 2: same-category siblings render under the CTA —
    // a hop deeper without a new search. Round 3: the stepper/CTA left the
    // content, so the related row is the lazy tail — drag until it builds
    // (ensureVisible can't find unbuilt slivers).
    for (
      var i = 0;
      i < 4 &&
          find.text(const AppStrings('ar').relatedTitle).evaluate().isEmpty;
      i++
    ) {
      await t.dragFrom(const Offset(195, 600), const Offset(0, -600));
      await t.pumpAndSettle();
    }
    expect(find.text(const AppStrings('ar').relatedTitle), findsOneWidget);

    // The stepper quantity lands on the quote line (addQty, not add(1)).
    // The bar is pinned — always tappable, no scroll dance.
    await t.tap(find.text(const AppStrings('ar').addToQuote));
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsWidgets);
    expect(cart.state.lines.single.qty, 3);

    // CATALOG-UX round 7: back on the detail, the "in cart" hint shows the
    // running qty for THIS product (3 landed above).
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    // (first back = quote -> detail; the hint rides the pinned bar)
    expect(find.text(const AppStrings('ar').cartHasItem(3)), findsOneWidget);
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('أعواد شيش طاووك'));
    await t.pumpAndSettle();
    expect(find.text('أعواد شيش طاووك'), findsOneWidget);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
    'catalog grid stretches with the window: 3 cols tablet, 4 desktop',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      Future<int> columnsAt(Size size) async {
        await t.binding.setSurfaceSize(size);
        addTearDown(() => t.binding.setSurfaceSize(null));
        await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
        await t.pumpAndSettle();
        final grid = t.renderObject<RenderSliverGrid>(find.byType(SliverGrid));
        final count =
            (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
                .crossAxisCount;
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(milliseconds: 200));
        return count;
      }

      expect(await columnsAt(const Size(810, 1200)), 3); // tablet
      // UX2: desktop now carries the 280px filter sidebar — the grid area
      // (window − 281 sidebar/divider − 32 grid padding) crosses the 1024
      // desktop threshold at a 1337 window; 1366 = a real desktop viewport.
      expect(await columnsAt(const Size(1366, 1200)), 4); // desktop
      expect(await columnsAt(const Size(390, 1200)), 2); // mobile unchanged
    },
  );

  testWidgets(
    'CARD-UX: add flips to a check then reverts; wholesale hint rides retail mode only',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      // Retail mode: زيبر (136) carries a real wholesale tier (242 < 245) —
      // the card advertises it under the retail price.
      await t.enterText(find.byType(TextField), 'زيبر');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.text('سعر الجملة: 242 ج.م'), findsOneWidget);

      // Wholesale mode FIRST — the switch sits at the top of the page;
      // toggling AFTER the add-scroll below would leave it off-screen and
      // the tap would silently no-op. The main price IS the wholesale
      // price — the hint would be noise, so it disappears.
      final wholesaleSwitch = find.byWidgetPredicate(
        (w) => w is Switch && w.value == false,
      );
      expect(wholesaleSwitch, findsOneWidget);
      await t.tap(wholesaleSwitch);
      await t.pumpAndSettle();
      expect(find.text('سعر الجملة: 242 ج.م'), findsNothing);
      expect(find.text('242'), findsOneWidget);

      // Tap [+] on the single visible card → the icon flips to a check
      // (explicit pumps — pumpAndSettle would burn the revert timer). The
      // card's bottom (price row) sits below the fold at the default test
      // viewport — same ensureVisible dance as the tap-through test above.
      await t.ensureVisible(find.byIcon(Icons.add_circle_rounded));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add_circle_rounded));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.byIcon(Icons.add_circle_rounded), findsNothing);

      // ~0.9s later the feedback reverts to the + affordance.
      await t.pump(const Duration(milliseconds: 700));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.add_circle_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets(
    'CATALOG-UX: sort menu reorders the shelf; end-of-shelf footer closes it',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      // Open the sort menu, pick "price: low to high" — the LOCAL recompute
      // is monotonic on the effective (retail) price.
      await t.tap(find.byIcon(Icons.sort_rounded));
      await t.pumpAndSettle();
      await t.tap(find.text(const AppStrings('ar').sortPriceAsc));
      await t.pumpAndSettle();
      expect(cubit.state.sort, CatalogSort.priceAsc);
      final prices = cubit.state.visible.map((p) => p.retailPrice).toList();
      expect(prices, equals([...prices]..sort()));

      // Best sellers first: every bestSeller precedes every plain item, and
      // ties keep the seed order (List.sort is unstable — pinned on purpose).
      await t.tap(find.byIcon(Icons.sort_rounded));
      await t.pumpAndSettle();
      await t.tap(find.text(const AppStrings('ar').sortBestSellers));
      await t.pumpAndSettle();
      expect(cubit.state.sort, CatalogSort.bestSellers);
      final firstPlain = cubit.state.visible.indexWhere((p) => !p.bestSeller);
      expect(
        cubit.state.visible.skip(firstPlain).any((p) => p.bestSeller),
        isFalse,
      );

      // Reveal the whole shelf AND reach the physical bottom: the reveal
      // condition can exit mid-list (each reveal grows the content again),
      // and the footer sliver is only BUILT inside the lazy viewport —
      // keep dragging until the end line actually materializes.
      final footer = find.text(
        const AppStrings('ar').shelfEnd(cubit.state.visible.length),
      );
      for (var i = 0; i < 40 && footer.evaluate().isEmpty; i++) {
        await t.drag(find.byType(CustomScrollView), const Offset(0, -3000));
        await t.pumpAndSettle();
      }
      expect(footer, findsOneWidget);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets(
    'TASK 34-S16: unknown product code → localized body + way back to the grid',
    (t) async {
      // Deep-link shape: the unknown detail is the entry route — no stack to
      // pop, so the CTA must go('/home') instead.
      // TASK 34-P5: the detail page reads its row through CatalogCubit — the
      // harness provides the shell-scoped cubit just like the real shell does.
      final router = GoRouter(
        initialLocation: '/home/product/NOPE',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('CATALOG')),
          ),
          GoRoute(
            path: '/home/product/:code',
            builder: (_, s) => BlocProvider(
              create: (_) =>
                  CatalogCubit(repo: sl<ProductRepository>())..load(),
              child: ProductDetailPage(code: s.pathParameters['code']!),
            ),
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

      // Localized not-found body + the offending code as data.
      expect(find.text(const AppStrings('ar').shopNoResults), findsOneWidget);
      expect(find.text('#NOPE'), findsOneWidget);

      // The CTA has a way home even with an empty stack.
      await t.tap(find.text(const AppStrings('ar').back));
      await t.pumpAndSettle();
      expect(find.text('CATALOG'), findsOneWidget);
      expect(find.text(const AppStrings('ar').shopNoResults), findsNothing);
    },
  );

  testWidgets(
    'TASK 34-S5: search clear suffix appears with a query, tap restores the shelf',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      // Empty query → no clear button.
      expect(find.byIcon(Icons.close_rounded), findsNothing);

      await t.enterText(find.byType(TextField), 'صنف مش موجودش خالص');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      // One tap clears the field AND the query — grid restored, no dead text.
      await t.tap(find.byIcon(Icons.close_rounded));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(find.text('صنف مش موجودش خالص'), findsNothing);
      expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
      expect(cubit.state.query, isEmpty);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets(
    'TASK 33-S1: zero hits → noResults guidance, clear filters → grid restored',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextField), 'صنف مش موجودش خالص');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      // CATALOG-UX round 7: the empty state echoes the QUERY back, not the
      // generic copy — the worker sees WHAT found nothing.
      expect(
        find.text(
          const AppStrings('ar').searchNoResultsFor('صنف مش موجودش خالص'),
        ),
        findsOneWidget,
      );
      expect(find.text(const AppStrings('ar').clearFilters), findsOneWidget);
      expect(find.text('كيس زيبر مكسرات'), findsNothing);

      await t.tap(find.text(const AppStrings('ar').clearFilters));
      await t.pumpAndSettle();
      expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
      expect(find.text(const AppStrings('ar').noResults), findsNothing);
      // The controlled field itself was emptied too — no dead query left.
      expect(find.text('صنف مش موجودش خالص'), findsNothing);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets(
    'TASK 34-P3: search keystrokes are debounced 250ms — no filter until the window elapses',
    (t) async {
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextField), 'شاليموه');
      // One frame flush — pumpAndSettle advances the fake clock in 100ms
      // steps and would fire the timer. Before the window elapses: the field
      // shows the text, the cubit query is untouched — no per-keystroke
      // re-filter of the 53-row shelf.
      await t.pump();
      expect(cubit.state.query, isEmpty);
      expect(find.text('كيس زيبر مكسرات'), findsOneWidget);

      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(cubit.state.query, 'شاليموه');
      expect(find.text('شاليموه سوستة'), findsOneWidget);
      expect(find.text('كيس زيبر مكسرات'), findsNothing);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets(
    'TASK T1: category coach mark shows once — dismissal persists across builds',
    (t) async {
      // UX2: the coach bubble points at the inline chips row — a MOBILE
      // placement, so declare the phone viewport (default 800x600 = tablet
      // band, chips in drawer).
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final store = _FakeCoachStore();
      Widget harnessWith(CatalogCubit cubit) =>
          catalogHarness(cubit, CartCubit(), makeSync(), coachStore: store);

      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(harnessWith(cubit));
      await t.pumpAndSettle();
      // First build: the bubble points at the category chips row (AR harness).
      expect(
        find.text(const AppStrings('ar').shopCoachCategorySwitcher),
        findsOneWidget,
      );
      expect(
        find.text(const AppStrings('ar').coachDontShowAgain),
        findsOneWidget,
      );

      await t.tap(find.text(const AppStrings('ar').coachDontShowAgain));
      await t.pumpAndSettle();
      expect(store.isDismissedSync('shop.categorySwitcher'), isTrue);
      expect(
        find.text(const AppStrings('ar').shopCoachCategorySwitcher),
        findsNothing,
      );

      // Second build of the page (fresh state, same store): stays hidden.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
      final cubit2 = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(harnessWith(cubit2));
      await t.pumpAndSettle();
      expect(
        find.text(const AppStrings('ar').shopCoachCategorySwitcher),
        findsNothing,
      );
      expect(
        find.text(const AppStrings('ar').coachDontShowAgain),
        findsNothing,
      );

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('CATALOG-UX round 10 (B10-4): most-ordered strip mines the quote '
      'history and hides while searching', (t) async {
    // Seed history DIRECTLY (no outbox round-trip): two quotes — 229
    // carried 34 units total (24 + 10), 136 carried 3.
    sl.registerSingleton<QuoteItemRepository>(
      QuoteItemRepository(db: db, company: supplies),
    );
    // B11-4: the strip now filters cancelled/old quotes — it reads them.
    sl.registerSingleton<QuoteRepository>(
      QuoteRepository(db: db, company: supplies),
    );
    // SHOP-PERF P4: the strip's orchestration reads through the query
    // service seam, not the repositories directly.
    sl.registerSingleton<MostOrderedQuery>(
      MostOrderedQuery(quotes: sl(), items: sl()),
    );
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p136 = (await sl<ProductRepository>().byCode('136'))!;
    await db
        .into(db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: '11111111-1111-1111-1111-111111111111',
            companyId: supplies.companyId,
            status: const Value('sent'),
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
    await db
        .into(db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: '22222222-2222-2222-2222-222222222222',
            companyId: supplies.companyId,
            status: const Value('sent'),
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
    for (final (qid, p, qty) in [
      ('11111111-1111-1111-1111-111111111111', p229, 24),
      ('11111111-1111-1111-1111-111111111111', p136, 3),
      ('22222222-2222-2222-2222-222222222222', p229, 10),
    ]) {
      await db
          .into(db.quoteItems)
          .insert(
            QuoteItemsCompanion.insert(
              id: '${p.code}-$qty',
              companyId: supplies.companyId,
              quoteId: qid,
              productId: p.id,
              priceSnapshot: p.retailPrice,
              qty: Value(qty),
            ),
          );
    }

    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
    await t.pumpAndSettle();

    // The strip renders: header + per-product totals ('×34' = 24 + 10).
    expect(find.text(const AppStrings('ar').mostOrdered), findsOneWidget);
    expect(find.text('×34'), findsOneWidget);
    expect(find.text('×3'), findsOneWidget);

    // A query hides the strip — the shelf answers the search, not the
    // history mining.
    await t.enterText(find.byType(TextField), 'زيبر');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text(const AppStrings('ar').mostOrdered), findsNothing);
    expect(find.text('×34'), findsNothing);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
    'UX2: tablet hosts the filters in the endDrawer behind the tune button',
    (t) async {
      await t.binding.setSurfaceSize(const Size(810, 1200));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
      await t.pumpAndSettle();

      // Tablet band: the inline chips are gone; the tune button (tooltip +
      // semantic label = shopFilters) is the filter affordance.
      expect(find.byType(ChoiceChip), findsNothing);
      final tune = find.byTooltip(const AppStrings('ar').shopFilters);
      expect(tune, findsOneWidget);
      await t.tap(tune);
      await t.pumpAndSettle();

      // The SAME chips render inside the drawer, wired to the SAME cubit —
      // picking one filters the shelf behind the barrier.
      await t.tap(find.textContaining('أكياس وتغليف ('));
      await t.pumpAndSettle();
      expect(cubit.state.category, isNotEmpty);
      expect(find.text('أعواد شيش طاووك'), findsNothing);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );
}

/// T1: minimal in-memory CoachMarkStore fake for the catalog wiring test.
class _FakeCoachStore implements CoachMarkStore {
  final _dismissed = <String>{};

  bool isDismissedSync(String markId) => _dismissed.contains(markId);

  @override
  Future<bool> isDismissed(String markId) async => _dismissed.contains(markId);

  @override
  Future<void> dismiss(String markId) async => _dismissed.add(markId);
}

/// CATALOG-UX round 7: in-memory [RecentSearchesStore] — mirrors the
/// SharedPreferences store's dedupe+cap contract.
class _FakeRecentSearchesStore implements RecentSearchesStore {
  List<String> items = const [];

  @override
  Future<List<String>> read() async => items;

  @override
  Future<void> record(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final seen = <String>{};
    items = [q, ...items].where(seen.add).take(5).toList();
  }
}
