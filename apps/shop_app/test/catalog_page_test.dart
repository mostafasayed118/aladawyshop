import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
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
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';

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
  }) =>
      MaterialApp(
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
          ],
          child: ShopCatalogPage(coachMarkStore: coachStore),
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

  testWidgets('grid renders, chip + search filter, switch reprices', (t) async {
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(catalogHarness(cubit, CartCubit(), makeSync()));
    await t.pumpAndSettle();
    // AppBar title is the count-free storefront name (no frozen "53").
    expect(find.text('العدوي شوب'), findsOneWidget);
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
    expect(find.text('أعواد شيش طاووك'), findsOneWidget);
    // D1: real bundled imagery renders on the shelf cards.
    expect(find.byType(Image), findsWidgets);

    await t.tap(find.text('أكياس وتغليف'));
    await t.pumpAndSettle();
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);
    expect(find.text('أعواد شيش طاووك'), findsNothing);

    await t.tap(find.text('الكل'));
    await t.pumpAndSettle();
    // TASK 34-P3: search is debounced 250ms — advance the fake clock first.
    await t.enterText(find.byType(TextField), 'شاليموه');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text('شاليموه سوستة'), findsOneWidget);
    expect(find.text('كيس زيبر مكسرات'), findsNothing);

    // زيبر 136: retail 245 (real site price), wholesale tier 242 reprices
    // instantly on the toggle.
    await t.enterText(find.byType(TextField), 'زيبر');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.textContaining('245 ج.م'), findsOneWidget);
    // Two Switches on screen (wholesale + banner connectivity): the wholesale
    // one is the only OFF switch here (banner starts online).
    final wholesaleSwitch = find.byWidgetPredicate(
      (w) => w is Switch && w.value == false,
    );
    expect(wholesaleSwitch, findsOneWidget);
    await t.tap(wholesaleSwitch);
    await t.pumpAndSettle();
    expect(find.textContaining('242 ج.م'), findsOneWidget);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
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
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider(create: (_) => makeSync()),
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
    // D1: the detail hero carries the real product photo.
    expect(find.byType(Image), findsWidgets);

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
      expect(await columnsAt(const Size(1200, 1200)), 4); // desktop
      expect(await columnsAt(const Size(390, 1200)), 2); // mobile unchanged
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
      expect(find.text(const AppStrings('ar').shopNotFound), findsOneWidget);
      expect(find.text('#NOPE'), findsOneWidget);

      // The CTA has a way home even with an empty stack.
      await t.tap(find.text(const AppStrings('ar').back));
      await t.pumpAndSettle();
      expect(find.text('CATALOG'), findsOneWidget);
      expect(find.text(const AppStrings('ar').shopNotFound), findsNothing);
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
      expect(find.text(const AppStrings('ar').noResults), findsOneWidget);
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
}

/// T1: minimal in-memory CoachMarkStore fake for the catalog wiring test.
class _FakeCoachStore implements CoachMarkStore {
  final _dismissed = <String>{};

  bool isDismissedSync(String markId) => _dismissed.contains(markId);

  @override
  Future<bool> isDismissed(String markId) async =>
      _dismissed.contains(markId);

  @override
  Future<void> dismiss(String markId) async => _dismissed.add(markId);
}
