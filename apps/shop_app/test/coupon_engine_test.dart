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
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';
import 'demo_coupons.dart';

/// SHOP-CLIENT tasks 1+3 + SHOP-CLOSE-LOOP: the pure coupon engine
/// (percent/fixed, caps, typed failures), its wiring into CartCubit totals +
/// the in-memory delivery draft, and the page display. Applies validate
/// against a CALLER-SUPPLIED catalog  tests pass the demo fixture (the
/// production source is the server catalog, DioCouponCatalog).
void main() {
  final now = DateTime(2026, 10, 2, 12);

  group('CouponEngine (pure)', () {
    test('valid percent: WELCOME10 takes 10% of the subtotal', () {
      final def = CouponEngine.find(
        'welcome10',
        catalog: demoCouponCatalog,
      )!; // case-insensitive
      expect(def.kind, CouponKind.percent);
      expect(CouponEngine.compute(def: def, subtotal: 200, now: now), 20.0);
    });

    test('valid fixed: SAVE25 takes a flat 25', () {
      final def = CouponEngine.find('SAVE25', catalog: demoCouponCatalog)!;
      expect(def.kind, CouponKind.fixed);
      expect(CouponEngine.compute(def: def, subtotal: 100, now: now), 25.0);
    });

    test('over-cap clamp: BIG50 caps at 50, subtotal caps on top', () {
      final big = CouponEngine.find('BIG50', catalog: demoCouponCatalog)!;
      // 20% of 1000 = 200 → per-coupon cap 50.
      expect(CouponEngine.compute(def: big, subtotal: 1000, now: now), 50.0);
      // Under the cap: 20% of 100 = 20.
      expect(CouponEngine.compute(def: big, subtotal: 100, now: now), 20.0);
      // Subtotal clamp: fixed 25 on a 10 subtotal can never overpay.
      final save = CouponEngine.find('SAVE25', catalog: demoCouponCatalog)!;
      expect(CouponEngine.compute(def: save, subtotal: 10, now: now), 10.0);
    });

    test('invalid code path: unknown codes find nothing', () {
      // The typed invalid failure surfaces at the lookup/cubit boundary —
      // compute() only ever receives a RESOLVED definition.
      expect(CouponEngine.find('NOPE', catalog: demoCouponCatalog), isNull);
      expect(CouponEngine.find('  ', catalog: demoCouponCatalog), isNull);
    });

    test(
      'expired throws a typed CouponFailure.expired (inclusive boundary)',
      () {
        final def = CouponEngine.find('EXPIRED1', catalog: demoCouponCatalog)!;
        expect(
          () => CouponEngine.compute(def: def, subtotal: 100, now: now),
          throwsA(
            isA<CouponFailure>().having(
              (f) => f.kind,
              'kind',
              CouponFailureKind.expired,
            ),
          ),
        );
        // One tick before the inclusive end is still valid.
        expect(
          CouponEngine.compute(
            def: def,
            subtotal: 100,
            now: DateTime(2026, 9, 30, 23, 59, 58),
          ),
          10.0,
        );
      },
    );
  });

  group('CartCubit wiring (display-only totals)', () {
    late List<Product> all;
    late CartCubit cart;

    setUpAll(() async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      all = await ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      ).all();
      await db.close();
    });

    setUp(() => cart = CartCubit(couponCatalog: () async => demoCouponCatalog));
    tearDown(() => cart.close());

    Product byCode(String code) => all.firstWhere((p) => p.code == code);

    test(
      'applyCoupon stores the definition; payable reprices per tier',
      () async {
        // '229': retail 40 / wholesale 38.
        cart.add(byCode('229'));
        cart.add(byCode('229'));
        await cart.applyCoupon('WELCOME10', now: now);
        expect(cart.state.coupon?.code, 'WELCOME10');
        expect(cart.state.total(RetailStrategy()), 80.0);
        expect(cart.state.discount(RetailStrategy()), 8.0);
        expect(cart.state.payable(RetailStrategy()), 72.0);
        // The percent re-computes against the wholesale subtotal (76).
        expect(cart.state.payable(WholesaleStrategy()), closeTo(68.4, 0.001));
      },
    );

    test(
      'unknown code throws CouponFailure.invalid; state unchanged',
      () async {
        cart.add(byCode('229'));
        await expectLater(
          cart.applyCoupon('NOPE', now: now),
          throwsA(
            isA<CouponFailure>().having(
              (f) => f.kind,
              'kind',
              CouponFailureKind.invalid,
            ),
          ),
        );
        expect(cart.state.coupon, isNull);
        expect(cart.state.payable(RetailStrategy()), 40.0);
      },
    );

    test(
      'expired code throws CouponFailure.expired; state unchanged',
      () async {
        cart.add(byCode('229'));
        await expectLater(
          cart.applyCoupon('EXPIRED1', now: now),
          throwsA(
            isA<CouponFailure>().having(
              (f) => f.kind,
              'kind',
              CouponFailureKind.expired,
            ),
          ),
        );
        expect(cart.state.coupon, isNull);
      },
    );

    test('clearCoupon reverts the payable to the plain total', () async {
      cart.add(byCode('229'));
      await cart.applyCoupon('SAVE25', now: now);
      expect(cart.state.payable(RetailStrategy()), 15.0); // 40 − 25
      cart.clearCoupon();
      expect(cart.state.coupon, isNull);
      expect(cart.state.payable(RetailStrategy()), 40.0);
    });

    test('delivery draft fields ride payable; clear() wipes everything', () {
      cart.add(byCode('229'));
      cart.setDelivery(
        address: '١٥ شارع التحرير',
        slotNote: 'الأحد صباحا',
        fee: 15,
      );
      expect(cart.state.deliveryAddress, '١٥ شارع التحرير');
      expect(cart.state.deliverySlotNote, 'الأحد صباحا');
      expect(cart.state.deliveryFee, 15);
      expect(cart.state.payable(RetailStrategy()), 55.0); // 40 + 15
      cart.clear();
      expect(cart.state.lines, isEmpty);
      expect(cart.state.coupon, isNull);
      expect(cart.state.deliveryAddress, isNull);
      expect(cart.state.deliverySlotNote, isNull);
      expect(cart.state.deliveryFee, isNull);
    });

    test('restore() preserves the in-memory coupon + delivery draft', () async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final drafts = DriftCartDraftStore(db);
      final c = CartCubit(
        drafts: drafts,
        products: products,
        couponCatalog: () async => demoCouponCatalog,
        saveDebounce: const Duration(milliseconds: 1),
      );
      try {
        c.add((await products.byCode('229'))!);
        await c.applyCoupon('WELCOME10', now: now);
        c.setDelivery(
          address: '١٥ شارع التحرير',
          slotNote: 'الأحد صباحا',
          fee: 15,
        );
        // Flush the debounced draft save, then boot-restore.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await c.restore();
        expect(c.state.lines.single.product.code, '229');
        // QA-2 UNFREEZE (2026-10-15, owner-ratified): the add()-staged
        // qty 1 heals to 24 (min 24/mult 12) — payable recomputes
        // 24×40 − 10% + 15 fee = 879.0 (was 1×40 − 4 + 15 = 51.0).
        expect(c.state.coupon?.code, 'WELCOME10');
        expect(c.state.deliveryAddress, '١٥ شارع التحرير');
        expect(c.state.deliverySlotNote, 'الأحد صباحا');
        expect(c.state.deliveryFee, 15);
        expect(c.state.payable(RetailStrategy()), 879.0);
      } finally {
        await c.close();
        await db.close();
      }
    });
  });

  group('QuotePage display (widget)', () {
    testWidgets('applied coupon shows code + −discount; X reverts the total', (
      t,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final cart = CartCubit(couponCatalog: () async => demoCouponCatalog)
        ..add((await products.byCode('229'))!)
        ..add((await products.byCode('229'))!);
      await cart.applyCoupon('WELCOME10', now: DateTime(2026, 10, 2, 12));

      // Tall viewport (repo lesson): the cart page is a lazy ListView.
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider(create: (_) => CatalogCubit(repo: products)),
                  ],
                  child: const QuotePage(),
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
        ),
      );
      await t.pumpAndSettle();

      // 80 − 8: the code, the −discount and the payable all render.
      expect(find.text('WELCOME10'), findsOneWidget);
      expect(find.text('-8 ج.م'), findsOneWidget);
      expect(find.text('72 ج.م'), findsOneWidget);

      // The X (unique icon) reverts the display to the plain total.
      await t.tap(find.byIcon(Icons.cancel_outlined));
      await t.pumpAndSettle();
      expect(find.text('-8 ج.م'), findsNothing);
      expect(find.text('WELCOME10'), findsNothing);
      expect(find.text('80 ج.م'), findsOneWidget);
      expect(cart.state.coupon, isNull);

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });

    testWidgets('CATALOG-UX round 5: clear-all + one-tap undo restores', (
      t,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final str = AppStrings('ar');
      final cart = CartCubit()
        ..addQty((await products.byCode('229'))!, 24)
        ..addQty((await products.byCode('59'))!, 20);

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider(create: (_) => CatalogCubit(repo: products)),
                  ],
                  child: const QuotePage(),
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
        ),
      );
      await t.pumpAndSettle();

      // Clear-all empties the cart + announces via snackbar.
      await t.tap(find.byTooltip(str.cartClearAll));
      await t.pumpAndSettle();
      expect(cart.state.lines, isEmpty);
      expect(find.text(str.cartCleared), findsOneWidget);

      // Undo puts BOTH lines straight back (same quantities).
      await t.tap(find.text(str.undo));
      await t.pumpAndSettle();
      expect(cart.state.lines, hasLength(2));
      expect(cart.state.lines[0].product.code, '229');
      expect(cart.state.lines[0].qty, 24);
      expect(cart.state.lines[1].product.code, '59');
      expect(cart.state.lines[1].qty, 20);

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });

    testWidgets('CATALOG-UX round 8: line delete + undo (note restored)', (
      t,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final str = AppStrings('ar');
      final cart = CartCubit()
        ..addQty((await products.byCode('229'))!, 24)
        ..addQty((await products.byCode('59'))!, 20)
        ..setNote('59', 'الرقم ٢ الورقي');

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider(create: (_) => CatalogCubit(repo: products)),
                  ],
                  child: const QuotePage(),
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
        ),
      );
      await t.pumpAndSettle();

      // Deleting ONE row (the trash icon in its card) empties just that
      // line + announces it. Scope to the deleted card  the row shares
      // copy with other widgets. SHOP-FLIP: the identity line is a surface
      // Container (1 px bottom rule), not a GlassCard; the code rides a
      // "الكود <code>" mono line (no '#' prefix).
      final row229 = find.ancestor(
        of: find.text('${str.pdfCode} 229'),
        matching: find.byType(Container),
      );
      expect(row229, findsOneWidget);
      await t.tap(
        find.descendant(of: row229, matching: find.byTooltip(str.remove)),
      );
      await t.pumpAndSettle();
      expect(cart.state.lines, hasLength(1));
      expect(cart.state.lines.single.product.code, '59');
      expect(
        find.text(
          str.quoteLineRemoved(
            str.productName(
              'بكرة لاصق كريستال ١٥٠ متر',
              'Crystal Tape Roll 150m',
            ),
          ),
        ),
        findsOneWidget,
      );

      // Undo brings the line (and its floor qty) straight back. Order: the
      // survivor keeps its index, the undone line APPENDS.
      await t.tap(find.text(str.undo));
      await t.pumpAndSettle();
      expect(cart.state.lines, hasLength(2));
      expect(
        cart.state.lines.map((l) => l.product.code),
        containsAll(['229', '59']),
      );
      expect(
        cart.state.lines.firstWhere((l) => l.product.code == '229').qty,
        24,
      );
      // The untouched line's note survived the delete+undo cycle.
      expect(
        cart.state.lines.firstWhere((l) => l.product.code == '59').note,
        'الرقم ٢ الورقي',
      );

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });

    testWidgets('CATALOG-UX round 9: cart rows carry the floor hint', (
      t,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      // 136 = كيس زيبر مكسرات (minQty 3, unit كيلو, no multiple)  same
      // product the detail-page floor test uses, so the copy is identical.
      final cart = CartCubit()..add((await products.byCode('136'))!);

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider(create: (_) => CatalogCubit(repo: products)),
                  ],
                  child: const QuotePage(),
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
        ),
      );
      await t.pumpAndSettle();

      // The preemptive hint rides the row  same copy as the detail page.
      expect(find.text('أقل أوردر: 3 كيلو'), findsOneWidget);

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });

    testWidgets('delivery fee renders beside the payable', (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final cart = CartCubit()
        ..add((await products.byCode('229'))!)
        ..setDelivery(address: '١٥ شارع التحرير', fee: 15);

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider(create: (_) => CatalogCubit(repo: products)),
                  ],
                  child: const QuotePage(),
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
        ),
      );
      await t.pumpAndSettle();

      // 40 + 15  the fee row is data-only (amount is the information).
      expect(find.text('+15 ج.م'), findsOneWidget);
      expect(find.text('55 ج.م'), findsOneWidget);

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });

    testWidgets(
      'SHOP-CLOSE-LOOP coupon entry: apply through the SERVER-catalog seam; '
      'invalid keeps the typed code for correction',
      (t) async {
        final db = AppDatabase(NativeDatabase.memory());
        await seedSupplies(db, CompanyConfig('supplies'));
        final products = ProductRepository(
          db: db,
          company: CompanyConfig('supplies'),
        );
        final cart = CartCubit(couponCatalog: () async => demoCouponCatalog)
          ..add((await products.byCode('229'))!);

        t.view.physicalSize = const Size(1170, 6300);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);

        await t.pumpWidget(
          MaterialApp.router(
            routerConfig: GoRouter(
              initialLocation: '/quote',
              routes: [
                GoRoute(
                  path: '/quote',
                  builder: (_, _) => MultiBlocProvider(
                    providers: [
                      BlocProvider.value(value: cart),
                      BlocProvider(create: (_) => CatalogCubit(repo: products)),
                    ],
                    child: const QuotePage(),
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
          ),
        );
        await t.pumpAndSettle();
        final str = const AppStrings('ar');

        // The coupon field is the one carrying the offer icon.
        final couponField = find.ancestor(
          of: find.byIcon(Icons.local_offer_outlined),
          matching: find.byType(TextField),
        );
        // Unknown code → the field's own invalid line; the text STAYS so the
        // user can correct the typo (the field is not cleared on failure).
        await t.enterText(couponField, 'NOPE');
        await t.pump();
        await t.tap(find.byIcon(Icons.check_rounded));
        await t.pumpAndSettle();
        expect(find.text(str.couponInvalid), findsOneWidget);
        expect(cart.state.coupon, isNull);
        expect(find.text(str.couponCode), findsOneWidget); // label intact

        // Correcting to a server-catalog code applies: applied status line +
        // the applied-code row; the entry is cleared.
        await t.enterText(couponField, 'WELCOME10');
        await t.pump();
        await t.tap(find.byIcon(Icons.check_rounded));
        await t.pumpAndSettle();
        expect(find.text(str.couponApplied), findsOneWidget);
        expect(find.text('WELCOME10'), findsOneWidget);
        // One '229' = 40 subtotal; 10% = 4.
        expect(find.text('-4 ج.م'), findsOneWidget);
        expect(find.text('36 ج.م'), findsOneWidget);
        expect(cart.state.coupon?.code, 'WELCOME10');

        await cart.close();
        await db.close();
        await t.pump(const Duration(milliseconds: 200));
      },
    );

    testWidgets('SHOP-CLOSE-LOOP delivery entry: keystrokes mirror into the '
        'cubit draft; no fee appears (nothing sets one)', (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final cart = CartCubit()..add((await products.byCode('229'))!);

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider(create: (_) => CatalogCubit(repo: products)),
                  ],
                  child: const QuotePage(),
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
        ),
      );
      await t.pumpAndSettle();
      final str = const AppStrings('ar');

      final addressField = find.ancestor(
        of: find.text(str.deliveryAddress),
        matching: find.byType(TextField),
      );
      final slotField = find.ancestor(
        of: find.text(str.deliverySlot),
        matching: find.byType(TextField),
      );
      await t.enterText(addressField, '١٥ شارع التحرير');
      await t.pumpAndSettle();
      await t.enterText(slotField, 'الأحد صباحا');
      await t.pumpAndSettle();

      expect(cart.state.deliveryAddress, '١٥ شارع التحرير');
      expect(cart.state.deliverySlotNote, 'الأحد صباحا');
      expect(cart.state.deliveryFee, isNull);
      // Typing the address did NOT clobber the slot and vice versa —
      // setDelivery passes the sibling text on every keystroke.
      expect(find.text('40 ج.م'), findsOneWidget);

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });
  });
}
