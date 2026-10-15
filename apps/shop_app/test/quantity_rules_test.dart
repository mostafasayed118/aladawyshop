import 'package:adawy_core/adawy_core.dart';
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
import 'package:shop_app/features/quote/presentation/pages/cart_page.dart';
import 'package:shop_app/features/quote/services/quantity_rules.dart';

import 'notifications_test_support.dart' show silentCubitWithOwnDb;

/// QA-2 T-QTY additive tests (PHASE-2 ruling, 2026-10-15): the shared
/// quantity-rules contract + the cart stepper wiring. The setQty/restore
/// cubit WIRING is separate adjudication (frozen-diagnostic staging
/// conflict — QA-2 report), so its case matrix here pins the SAME
/// semantics at the shared helper level that wiring will call.
void main() {
  late AppDatabase db;
  late ProductRepository products;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    products = ProductRepository(
      db: db,
      company: CompanyConfig('supplies'),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('QA-2 clampQty — the ruling matrix on REAL seed rows', () {
    test('10/5 row (code 198): 12→10, 17→15, 7→10, 15 and 20 pass through',
        () async {
      final p = (await products.byCode('198'))!;
      expect(p.minQty, 10);
      expect(p.qtyMultiple, 5);
      int c(int q) => clampQty(q, minQty: p.minQty, qtyMultiple: p.qtyMultiple);
      expect(c(12), 10);
      expect(c(17), 15);
      expect(c(7), 10);
      expect(c(15), 15);
      expect(c(20), 20);
    });

    test('24/12 row (code 229): a stale below-floor 12 heals UP to 24',
        () async {
      final p = (await products.byCode('229'))!;
      expect(clampQty(12, minQty: p.minQty, qtyMultiple: p.qtyMultiple), 24);
    });

    test('unconstrained row (code 136, min 3 / multiple 1): floor only',
        () async {
      final p = (await products.byCode('136'))!;
      int c(int q) => clampQty(q, minQty: p.minQty, qtyMultiple: p.qtyMultiple);
      expect(c(2), 3);
      expect(c(3), 3);
      expect(c(4), 4);
      expect(c(247), 247);
    });
  });

  group('QA-2 stepper math — jump shapes + floor gate', () {
    test('10/5 row: + jumps 10→15→20, − steps 20→15→10 (never 9, never 12)',
        () async {
      final p = (await products.byCode('198'))!;
      var qty = 10;
      qty = steppedUpQty(qty, minQty: p.minQty, qtyMultiple: p.qtyMultiple);
      expect(qty, 15);
      qty = steppedUpQty(qty, minQty: p.minQty, qtyMultiple: p.qtyMultiple);
      expect(qty, 20);
      qty = steppedDownQty(qty, minQty: p.minQty, qtyMultiple: p.qtyMultiple);
      expect(qty, 15);
      qty = steppedDownQty(qty, minQty: p.minQty, qtyMultiple: p.qtyMultiple);
      expect(qty, 10);
    });

    test('canDecrementQty: false AT the floor, true above it', () async {
      final p = (await products.byCode('198'))!;
      expect(canDecrementQty(10, minQty: p.minQty), isFalse);
      expect(canDecrementQty(15, minQty: p.minQty), isTrue);
    });
  });

  group('QA-2 cubit floor stays (grid/scan landing pinned)', () {
    test('addQty(p, p.minQty) lands exactly the floor and holds', () async {
      final p = (await products.byCode('198'))!;
      final cart = CartCubit();
      addTearDown(cart.close);
      cart.addQty(p, p.minQty);
      expect(cart.state.lines.single.qty, 10);
    });
  });

  group('QA-2 cart stepper wiring (widget)', () {
    testWidgets(
      'plus jumps by the multiple 10→15→20; minus disabled at the floor, '
      'enabled above it',
      (t) async {
        final p = (await products.byCode('198'))!;
        final cart = CartCubit()..addQty(p, p.minQty);
        final catalog = CatalogCubit(repo: products);
        addTearDown(() async {
          await cart.close();
          await catalog.close();
        });
        await t.pumpWidget(
          MultiBlocProvider(
            providers: [
              // NotificationsBell harness patch (frozen-suite shape).
              BlocProvider.value(value: silentCubitWithOwnDb()),
              BlocProvider.value(value: cart),
              BlocProvider.value(value: catalog),
            ],
            child: MaterialApp.router(
              routerConfig: GoRouter(
                initialLocation: '/cart',
                routes: [
                  GoRoute(path: '/cart', builder: (_, _) => const CartPage()),
                  GoRoute(
                    path: '/home/quote',
                    builder: (_, _) => const Scaffold(body: Text('QUOTE')),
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
          ),
        );
        await t.pump();

        IconButton minus() => t.widget<IconButton>(
              find.ancestor(
                of: find.byIcon(Icons.remove_circle_outline_rounded),
                matching: find.byType(IconButton),
              ),
            );

        expect(minus().onPressed, isNull, reason: 'disabled AT the floor');

        Future<void> tapPlus() => t.tap(
              find.widgetWithIcon(
                IconButton,
                Icons.add_circle_outline_rounded,
              ),
            );
        Future<void> tapMinus() => t.tap(
              find.widgetWithIcon(
                IconButton,
                Icons.remove_circle_outline_rounded,
              ),
            );

        await tapPlus();
        await t.pump();
        expect(find.text('15'), findsOneWidget);

        await tapPlus();
        await t.pump();
        expect(find.text('20'), findsOneWidget);
        expect(minus().onPressed, isNotNull, reason: 'enabled above the floor');

        await tapMinus();
        await t.pump();
        expect(find.text('15'), findsOneWidget);

        await tapMinus();
        await t.pump();
        expect(find.text('10'), findsOneWidget);
        expect(minus().onPressed, isNull, reason: 'disabled again AT the floor');
      },
    );
  });
}
