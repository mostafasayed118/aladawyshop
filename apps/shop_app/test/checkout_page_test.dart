import 'dart:async';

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
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/checkout_page.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/rating/review_prompter.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/shared/data/egypt_governorates.dart';
import 'fakes.dart';

/// Q-FIX-5 (shop bug-hunt QUOTE wave): the checkout page's additive gate —
/// a bug-fix-only wave needs the submit choreography pinned before/after the
/// mounted-guard, mirror and cap fixes. Harness mirrors quote_page_test.dart:
/// stub router (markers, never the production shell), fake providers over one
/// in-memory Drift db, zero live calls.
void main() {
  late AppDatabase db;
  late ProductRepository products;
  late QuoteService service;
  late List<Product> shelf;
  final prompter = _FakeReviewPrompter();
  final str = AppStrings('ar');
  final supplies = CompanyConfig('supplies');

  setUp(() async {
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
    OutboxService? outbox,
  }) {
    // Injected ALWAYS: this suite never registers sl<>, so the page's
    // getter fallback (`widget.outboxService ?? sl<OutboxService>()`)
    // must never fire.
    final resolvedOutbox = outbox ?? OutboxService(db: db, company: supplies);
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
              outboxService: resolvedOutbox,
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
        GoRoute(path: '/gone', builder: (_, _) => const Text('GONE')),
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

  /// A valid form: identity + governorate + address  the CTA enables.
  /// G5 pattern (quote_page_test): the long form pushes the gov dropdown +
  /// CTA below the fold at the default test surface  ensureVisible first.
  Future<void> fillValidForm(WidgetTester t) async {
    await t.enterText(find.byType(TextField).at(0), 'محمود');
    await t.enterText(find.byType(TextField).at(1), '01012345678');
    await t.ensureVisible(find.byType(DropdownButton<int>));
    await t.pumpAndSettle();
    await t.tap(find.byType(DropdownButton<int>));
    await t.pumpAndSettle();
    await t.tap(find.text(kEgyptGovernorates[1].ar));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(2), '١٥ شارع التحرير');
    await t.pumpAndSettle();
  }

  Future<void> tapCta(WidgetTester t) async {
    await t.ensureVisible(find.byType(FilledButton));
    await t.pumpAndSettle();
    await t.tap(find.byType(FilledButton));
  }

  FilledButton cta(WidgetTester t) =>
      t.widget<FilledButton>(find.byType(FilledButton));

  testWidgets(
    'validation gates the CTA; a typed-short name shows its error',
    (t) async {
      final cart = seededCart();
      final catalog = CatalogCubit(repo: products)..load();
      final sync = buildSync();
      await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
      await t.pumpAndSettle();

      // Nothing typed  the CTA is the quiet signal (disabled, no errors).
      expect(cta(t).onPressed, isNull);
      expect(find.text(str.checkoutNameLength), findsNothing);

      // A 1-char name is invalid-at-once: inline error + CTA stays disabled.
      await t.enterText(find.byType(TextField).at(0), 'م');
      await t.pumpAndSettle();
      expect(find.text(str.checkoutNameLength), findsOneWidget);
      expect(cta(t).onPressed, isNull);

      // A valid form enables the CTA and clears the error.
      await fillValidForm(t);
      expect(cta(t).onPressed, isNotNull);

      await cart.close();
      await catalog.close();
      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('offline submit lands the queued snackbar, never thank-you', (
    t,
  ) async {
    final cart = seededCart();
    final catalog = CatalogCubit(repo: products)..load();
    final connectivity = ManualConnectivity()..setOnline(false);
    final sync = buildSync(connectivity: connectivity);
    await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
    await t.pumpAndSettle();
    await fillValidForm(t);
    expect(cta(t).onPressed, isNotNull);

    await tapCta(t);
    await t.pumpAndSettle();

    // QUEUED HONESTY: offline  the queued message; the page stays, the
    // cart cleared, the quote persisted locally.
    expect(find.text(str.quoteSentQueued), findsOneWidget);
    expect(find.text('THANKYOU-TARGET'), findsNothing);
    expect(cart.state.lines, isEmpty);
    expect(
      await QuoteRepository(db: db, company: supplies).all(),
      hasLength(1),
    );

    await cart.close();
    await catalog.close();
    connectivity.dispose();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('online drained submit pushes the thank-you target', (t) async {
    final cart = seededCart();
    final catalog = CatalogCubit(repo: products)..load();
    final sync = buildSync();
    await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
    await t.pumpAndSettle();
    await fillValidForm(t);

    await tapCta(t);
    await t.pumpAndSettle();

    expect(find.text('THANKYOU-TARGET'), findsOneWidget);
    expect(cart.state.lines, isEmpty);

    await cart.close();
    await catalog.close();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
    'floor violation surfaces the typed message, cart retained',
    (t) async {
      // QA-2 UNFREEZE (2026-10-15, owner-ratified): stage the INVALID qty
      // directly through the UNCLAMPED addQty seam (was setQty('229', 2) —
      // setQty now clamps to the envelope). The banner assertions below
      // stay byte-identical: that is the test's intent.
      final cart = CartCubit(quotes: service)
        ..add(byCode('229'))
        ..addQty(byCode('229'), 1); // a raw held 2, below 229's 24 floor
      final catalog = CatalogCubit(repo: products)..load();
      final sync = buildSync();
      await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
      await t.pumpAndSettle();
      await fillValidForm(t);

      await tapCta(t);
      await t.pumpAndSettle();

      // 229 seed: minQty 24, qtyMultiple 12  qty 2 violates both.
      expect(find.text(str.quoteFloor('229', 24, 12)), findsOneWidget);
      expect(cart.state.lines, hasLength(1)); // retained
      expect(cta(t).onPressed, isNotNull); // spinner cleared, retryable
      expect(find.text('THANKYOU-TARGET'), findsNothing);

      await cart.close();
      await catalog.close();
      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('pop mid-submit: the parked chain resumes mounted-safe', (
    t,
  ) async {
    final cart = seededCart();
    final catalog = CatalogCubit(repo: products)..load();
    final gate = Completer<void>();
    final outbox = _GatedOutbox(db: db, company: supplies, gate: gate);
    final sync = buildSync();
    await t.pumpWidget(
      harness(t, cart: cart, catalog: catalog, sync: sync, outbox: outbox),
    );
    await t.pumpAndSettle();
    await fillValidForm(t);

    await tapCta(t);
    await t.pump(); // _sending frame; the chain parks inside pendingCount

    // Leave the page while the submit is parked  go() unmounts it.
    GoRouter.of(t.element(find.byType(CheckoutPage))).go('/gone');
    await t.pumpAndSettle();
    expect(find.text('GONE'), findsOneWidget);
    expect(find.byType(CheckoutPage), findsNothing);

    gate.complete();
    await t.pumpAndSettle();

    // The mounted guard returned BEFORE cart.clear(): the draft survives,
    // and no exception ever leaves the chain (the clean test end IS the pin).
    expect(cart.state.lines, hasLength(1));

    await cart.close();
    await catalog.close();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('typing identity mirrors into the cart as typed', (t) async {
    final cart = seededCart();
    final catalog = CatalogCubit(repo: products)..load();
    final sync = buildSync();
    await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField).at(0), 'محمود سيد');
    await t.enterText(find.byType(TextField).at(1), '01012345678');
    await t.pumpAndSettle();

    expect(cart.state.customerName, 'محمود سيد');
    expect(cart.state.customerPhone, '01012345678');

    // Clearing a field clears its mirror (empty → null, footer parity).
    await t.enterText(find.byType(TextField).at(1), '');
    await t.pumpAndSettle();
    expect(cart.state.customerPhone, isNull);

    await cart.close();
    await catalog.close();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('address budget equals the payload budget (composed prefix)', (
    t,
  ) async {
    final cart = seededCart();
    final catalog = CatalogCubit(repo: products)..load();
    final sync = buildSync();
    await t.pumpWidget(harness(t, cart: cart, catalog: catalog, sync: sync));
    await t.pumpAndSettle();

    // No governorate yet: the whole payload budget is typable.
    expect(
      t.widget<TextField>(find.byType(TextField).at(2)).maxLength,
      maxDeliveryFieldLength,
    );

    // After picking الجيزة the composed prefix (`الجيزة، `) comes off it.
    await t.tap(find.byType(DropdownButton<int>));
    await t.pumpAndSettle();
    await t.tap(find.text(kEgyptGovernorates[1].ar));
    await t.pumpAndSettle();
    final expected =
        maxDeliveryFieldLength - '${kEgyptGovernorates[1].ar}، '.length;
    expect(
      t.widget<TextField>(find.byType(TextField).at(2)).maxLength,
      expected,
    );

    await cart.close();
    await catalog.close();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });
}

/// TIPS-2 fake: the native review prompter is plugin-backed  never
/// constructed in tests (house seam pattern); the coordinator may decide
/// silent anyway  the fake only proves the page never touches sl<>.
class _FakeReviewPrompter implements ReviewPrompter {
  int calls = 0;
  @override
  Future<void> requestReview() async => calls++;
}

/// Q-FIX-1 gate: parks `pendingCount()` so the pop-mid-submit race is
/// deterministic (the real service completes within a microtask).
class _GatedOutbox extends OutboxService {
  final Completer<void> gate;
  _GatedOutbox({
    required super.db,
    required super.company,
    required this.gate,
  });

  @override
  Future<int> pendingCount() async {
    await gate.future;
    return super.pendingCount();
  }
}
