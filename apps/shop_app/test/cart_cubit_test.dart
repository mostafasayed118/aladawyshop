import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/domain/pricing.dart';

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
    cart.setQty('229', 5);
    expect(cart.state.lines.single.qty, 5);
    cart.setQty('229', 0);
    expect(cart.state.lines, isEmpty);
  });

  test('remove drops the line', () {
    cart.add(byCode('229'));
    cart.add(byCode('136'));
    cart.remove('229');
    expect(cart.state.lines.map((l) => l.product.code), ['136']);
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
