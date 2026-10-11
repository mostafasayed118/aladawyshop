import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/checkout_page.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/rating/data/rating_prefs.dart';
import 'package:shop_app/features/rating/review_prompter.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/shared/data/egypt_governorates.dart';
import 'fakes.dart';

/// R-AUD-6: the checkout -> rating GLUE  only a drained ONLINE submit's
/// thank-you landing drives the rating coordinator (the dialog shows, the
/// prompter records, the ATOMIC bump from R-FIX-2 persists through the
/// production call site); the QUEUED branch (offline) never touches it.
/// Harness mirrors the frozen checkout_page_test.dart shape (stub router,
/// fake providers over one in-memory Drift db, injected prompter) with
/// bounded ~20ms pumps only (no pumpAndSettle) and mock-backed prefs  the
/// REAL [RatingPrefs] the production call site uses.

class _RecordingPrompter implements ReviewPrompter {
  int calls = 0;

  @override
  Future<void> requestReview() async => calls++;
}

void main() {
  late AppDatabase db;
  late ProductRepository products;
  late QuoteService service;
  late List<Product> shelf;
  final prompter = _RecordingPrompter();
  final str = AppStrings('ar');
  final supplies = CompanyConfig('supplies');

  setUp(() async {
    prompter.calls = 0; // shared recorder: every test starts from zero
    SharedPreferences.setMockInitialValues(<String, Object>{
      'rating.success_count': 2,
    });
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, supplies);
    products = ProductRepository(db: db, company: supplies);
    shelf = await products.all();
    service = QuoteService(
      quotes: QuoteRepository(db: db, company: supplies),
      items: QuoteItemRepository(db: db, company: supplies),
      products: products,
      outbox: OutboxService(db: db, company: supplies),
      company: supplies,
    );
  });

  tearDown(() => db.close());

  Product byCode(String code) => shelf.firstWhere((p) => p.code == code);

  SyncCubit buildSync({ManualConnectivity? connectivity}) {
    final outbox = OutboxService(db: db, company: supplies);
    return SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: connectivity ?? ManualConnectivity(),
      productsApply: (_) async {},
      writeDebounce: const Duration(milliseconds: 1),
    );
  }

  Widget harness(
    WidgetTester t, {
    required CartCubit cart,
    required CatalogCubit catalog,
    required SyncCubit sync,
  }) {
    final router = GoRouter(
      initialLocation: '/home/checkout',
      routes: [
        GoRoute(
          path: '/home/checkout',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider.value(value: cart),
              BlocProvider.value(value: catalog),
              BlocProvider.value(value: sync),
            ],
            child: CheckoutPage(
              outboxService: OutboxService(db: db, company: supplies),
              reviewPrompter: prompter,
            ),
          ),
        ),
        GoRoute(
          path: '/home/thank-you',
          builder: (_, _) => const Text('THANKYOU-TARGET'),
        ),
        GoRoute(
          path: '/home/quotes/:id',
          builder: (_, _) => const Text('RECEIPT-TARGET'),
        ),
      ],
    );
    return MaterialApp.router(
      routerConfig: router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }

  CartCubit seededCart() {
    final cart = CartCubit(quotes: service)
      ..add(byCode('229'))
      ..setQty('229', 24);
    return cart;
  }

  Future<void> pumpSteps(WidgetTester t, {int steps = 4}) async {
    for (var i = 0; i < steps; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> pumpUntilGone(WidgetTester t, Finder finder) async {
    for (var i = 0; i < 10 && finder.evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(finder, findsNothing);
  }

  Future<void> fillValidForm(WidgetTester t) async {
    await t.enterText(find.byType(TextField).at(0), 'محمود');
    await t.enterText(find.byType(TextField).at(1), '01012345678');
    await t.ensureVisible(find.byType(DropdownButton<int>));
    await t.tap(find.byType(DropdownButton<int>));
    await pumpSteps(t, steps: 10);
    await t.tap(find.text(kEgyptGovernorates[1].ar));
    await pumpSteps(t, steps: 6);
    await t.enterText(find.byType(TextField).at(2), '١٥ شارع التحرير');
    await pumpSteps(t);
  }

  Future<void> tapCta(WidgetTester t) async {
    await t.ensureVisible(find.byType(FilledButton));
    await t.tap(find.byType(FilledButton));
  }

  testWidgets(
    'a drained ONLINE submit drives the coordinator: dialog over the '
    'thank-you landing, prompter records, the atomic bump persists 3',
    (t) async {
      final cart = seededCart();
      final catalog = CatalogCubit(repo: products)..load();
      final sync = buildSync();
      await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
      await pumpSteps(t, steps: 6);
      await fillValidForm(t);

      await tapCta(t);
      await pumpSteps(t, steps: 10);

      // The ONLINE drained landing: thank-you pushed AND the coordinator
      // decided show (mock count 2 -> atomic bump 3 = threshold). The call
      // site settles the route stack (one endOfFrame) BEFORE the
      // coordinator starts  a dialog pushed in the same turn as go_router's
      // own push is silently dropped by the page diff (proven during
      // triage), so this pin ALSO guards that settle barrier.
      expect(find.text('THANKYOU-TARGET'), findsOneWidget);
      expect(find.text(str.ratingPromptTitle), findsOneWidget);
      await t.tap(find.text(str.ratingPromptYes));
      await pumpUntilGone(t, find.text(str.ratingPromptTitle));
      expect(prompter.calls, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(RatingPrefs.kSuccessCountKey), 3);

      await cart.close();
      await catalog.close();
      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('the QUEUED branch never drives the coordinator', (t) async {
    final cart = seededCart();
    final catalog = CatalogCubit(repo: products)..load();
    final connectivity = ManualConnectivity()..setOnline(false);
    final sync = buildSync(connectivity: connectivity);
    await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
    await pumpSteps(t, steps: 6);
    await fillValidForm(t);

    await tapCta(t);
    await pumpSteps(t, steps: 10);

    // QUEUED HONESTY: the snackbar lands, NO thank-you, NO rating dialog,
    // and the counter is untouched (queued submits never count).
    expect(find.text(str.quoteSentQueued), findsOneWidget);
    expect(find.text('THANKYOU-TARGET'), findsNothing);
    expect(find.text(str.ratingPromptTitle), findsNothing);
    expect(prompter.calls, 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(RatingPrefs.kSuccessCountKey), 2);

    await cart.close();
    await catalog.close();
    connectivity.dispose();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });
}
