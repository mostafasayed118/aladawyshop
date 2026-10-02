import 'package:adawy_core/adawy_core.dart';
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
import 'package:shop_app/shared/domain/pricing.dart';

/// SHOP-CLIENT tasks 1+3: the pure coupon engine (percent/fixed, caps, typed
/// failures) and its DISPLAY-ONLY wiring into CartCubit totals + the
/// in-memory delivery draft. The submit money path is untouched.
void main() {
  final now = DateTime(2026, 10, 2, 12);

  group('CouponEngine (pure)', () {
    test('valid percent: WELCOME10 takes 10% of the subtotal', () {
      final def = CouponEngine.find('welcome10')!; // case-insensitive
      expect(def.kind, CouponKind.percent);
      expect(CouponEngine.compute(def: def, subtotal: 200, now: now), 20.0);
    });

    test('valid fixed: SAVE25 takes a flat 25', () {
      final def = CouponEngine.find('SAVE25')!;
      expect(def.kind, CouponKind.fixed);
      expect(CouponEngine.compute(def: def, subtotal: 100, now: now), 25.0);
    });

    test('over-cap clamp: BIG50 caps at 50, subtotal caps on top', () {
      final big = CouponEngine.find('BIG50')!;
      // 20% of 1000 = 200 → per-coupon cap 50.
      expect(CouponEngine.compute(def: big, subtotal: 1000, now: now), 50.0);
      // Under the cap: 20% of 100 = 20.
      expect(CouponEngine.compute(def: big, subtotal: 100, now: now), 20.0);
      // Subtotal clamp: fixed 25 on a 10 subtotal can never overpay.
      final save = CouponEngine.find('SAVE25')!;
      expect(CouponEngine.compute(def: save, subtotal: 10, now: now), 10.0);
    });

    test('invalid code path: unknown codes find nothing', () {
      // The typed invalid failure surfaces at the lookup/cubit boundary —
      // compute() only ever receives a RESOLVED definition.
      expect(CouponEngine.find('NOPE'), isNull);
      expect(CouponEngine.find('  '), isNull);
    });

    test('expired throws a typed CouponFailure.expired (inclusive boundary)',
        () {
      final def = CouponEngine.find('EXPIRED1')!;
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
    });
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

    setUp(() => cart = CartCubit());
    tearDown(() => cart.close());

    Product byCode(String code) => all.firstWhere((p) => p.code == code);

    test('applyCoupon stores the definition; payable reprices per tier', () {
      // '229': retail 40 / wholesale 38.
      cart.add(byCode('229'));
      cart.add(byCode('229'));
      cart.applyCoupon('WELCOME10', now: now);
      expect(cart.state.coupon?.code, 'WELCOME10');
      expect(cart.state.total(RetailStrategy()), 80.0);
      expect(cart.state.discount(RetailStrategy()), 8.0);
      expect(cart.state.payable(RetailStrategy()), 72.0);
      // The percent re-computes against the wholesale subtotal (76).
      expect(cart.state.payable(WholesaleStrategy()), closeTo(68.4, 0.001));
    });

    test('unknown code throws CouponFailure.invalid; state unchanged', () {
      cart.add(byCode('229'));
      expect(
        () => cart.applyCoupon('NOPE', now: now),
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
    });

    test('expired code throws CouponFailure.expired; state unchanged', () {
      cart.add(byCode('229'));
      expect(
        () => cart.applyCoupon('EXPIRED1', now: now),
        throwsA(
          isA<CouponFailure>().having(
            (f) => f.kind,
            'kind',
            CouponFailureKind.expired,
          ),
        ),
      );
      expect(cart.state.coupon, isNull);
    });

    test('clearCoupon reverts the payable to the plain total', () {
      cart.add(byCode('229'));
      cart.applyCoupon('SAVE25', now: now);
      expect(cart.state.payable(RetailStrategy()), 15.0); // 40 − 25
      cart.clearCoupon();
      expect(cart.state.coupon, isNull);
      expect(cart.state.payable(RetailStrategy()), 40.0);
    });

    test('delivery draft fields ride payable; clear() wipes everything', () {
      cart.add(byCode('229'));
      cart.setDelivery(address: '١٥ شارع التحرير', slotNote: 'الأحد صباحا', fee: 15);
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
        saveDebounce: const Duration(milliseconds: 1),
      );
      try {
        c.add((await products.byCode('229'))!);
        c.applyCoupon('WELCOME10', now: now);
        c.setDelivery(address: '١٥ شارع التحرير', slotNote: 'الأحد صباحا', fee: 15);
        // Flush the debounced draft save, then boot-restore.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await c.restore();
        expect(c.state.lines.single.product.code, '229');
        expect(c.state.coupon?.code, 'WELCOME10');
        expect(c.state.deliveryAddress, '١٥ شارع التحرير');
        expect(c.state.deliverySlotNote, 'الأحد صباحا');
        expect(c.state.deliveryFee, 15);
        expect(c.state.payable(RetailStrategy()), 51.0); // 40 − 4 + 15
      } finally {
        await c.close();
        await db.close();
      }
    });
  });

  group('QuotePage display (widget)', () {
    testWidgets('applied coupon shows code + −discount; X reverts the total',
        (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final cart = CartCubit()
        ..add((await products.byCode('229'))!)
        ..add((await products.byCode('229'))!)
        ..applyCoupon('WELCOME10', now: DateTime(2026, 10, 2, 12));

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

      // 40 + 15 — the fee row is data-only (amount is the information).
      expect(find.text('+15 ج.م'), findsOneWidget);
      expect(find.text('55 ج.م'), findsOneWidget);

      await cart.close();
      await db.close();
      await t.pump(const Duration(milliseconds: 200));
    });
  });
}
