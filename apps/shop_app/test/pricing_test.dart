import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// T8 gate: tier price selection is pure (instant switch, no reload).
void main() {
  late List<Product> all;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    all = await ProductRepository(db: db, company: supplies).all();
    await db.close();
  });

  Product byCode(String code) => all.firstWhere((p) => p.code == code);

  test('retail picks retail', () {
    expect(RetailStrategy().price(byCode('59')), 30.0);
  });

  test('wholesale picks wholesale when present', () {
    expect(WholesaleStrategy().price(byCode('229')), 38.0);
  });

  test('wholesale falls back to retail when absent', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    // all seed rows carry wholesale; prove the fallback path directly:
    final row = byCode('59');
    final noWholesale = row.copyWith(wholesalePrice: const drift.Value(null));
    expect(WholesaleStrategy().price(noWholesale), row.retailPrice);
    await db.close();
  });

  test('same store code, two tiers (price integrity)', () {
    for (final p in all) {
      final w = WholesaleStrategy().price(p);
      expect(w, lessThanOrEqualTo(p.retailPrice));
    }
  });
}
