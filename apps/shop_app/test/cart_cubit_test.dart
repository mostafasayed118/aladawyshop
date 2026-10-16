import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// T9 gate (UI state): add/remove/quantities/clear + tier totals.
void main() {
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

  test('add creates line, second add bumps qty', () {
    cart.add(byCode('229'));
    cart.add(byCode('229'));
    expect(cart.state.lines.length, 1);
    expect(cart.state.lines.single.qty, 2);
    expect(cart.state.count, 2);
  });

  test('add is per product code', () {
    cart.add(byCode('229'));
    cart.add(byCode('136'));
    expect(cart.state.lines.length, 2);
    expect(cart.state.count, 2);
  });

  test('setQty updates, zero removes', () {
    cart.add(byCode('229'));
    // QA-2 UNFREEZE (2026-10-15, owner-ratified): setQty clamps to the
    // valid envelope (min 24/mult 12 for 229) — was a free store of 5.
    cart.setQty('229', 5);
    expect(cart.state.lines.single.qty, 24);
    cart.setQty('229', 0);
    expect(cart.state.lines, isEmpty);
  });

  test('remove drops the line', () {
    cart.add(byCode('229'));
    cart.add(byCode('136'));
    cart.remove('229');
    expect(cart.state.lines.map((l) => l.product.code), ['136']);
  });

  test('T2a: setNote sets, qty edits keep, cap rejected at construction', () {
    cart.add(byCode('229'));
    cart.setNote('229', 'تسليم الأحد');
    expect(cart.state.lines.single.note, 'تسليم الأحد');
    // QA-2 UNFREEZE (2026-10-15, owner-ratified): setQty clamps to the
    // valid envelope (min 24/mult 12 for 229) — 5 lands 24; the follow-up
    // add is the UNCLAMPED legacy +1 bump (QA-2 ruling leg #5) → 24 + 1.
    cart.setQty('229', 5); // qty edit keeps the note
    expect(cart.state.lines.single.qty, 24);
    expect(cart.state.lines.single.note, 'تسليم الأحد');
    cart.add(byCode('229')); // qty bump keeps the note
    expect(cart.state.lines.single.qty, 25);
    expect(cart.state.lines.single.note, 'تسليم الأحد');
    // Equatable: note participates in line identity.
    expect(
      cart.state.lines.single,
      isNot(CartLine(product: byCode('229'), qty: 25)),
    );
    cart.setNote('229', null); // clear
    expect(cart.state.lines.single.note, isNull);
  });

  test('T2a: note over the 280 cap is rejected at construction', () {
    expect(
      () => CartLine(
        product: byCode('229'),
        qty: 1,
        note: 'a' * (CartLine.maxNoteLength + 1),
      ),
      throwsArgumentError,
    );
  });

  test('clear empties', () {
    cart.add(byCode('229'));
    cart.clear();
    expect(cart.state.lines, isEmpty);
    expect(cart.state.count, 0);
  });

  test('totals follow the tier (229: retail 40 / wholesale 38)', () {
    cart.add(byCode('229'));
    cart.add(byCode('229'));
    expect(cart.state.total(RetailStrategy()), 80.0);
    expect(cart.state.total(WholesaleStrategy()), 76.0);
  });
}
