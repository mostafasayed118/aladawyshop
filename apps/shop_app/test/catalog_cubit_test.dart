import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';

/// T8 gate: one load, local filter/search/tier-switch (no repo reload).
void main() {
  late AppDatabase db;
  late CatalogCubit cubit;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    cubit = CatalogCubit(repo: ProductRepository(db: db, company: supplies));
    await cubit.load();
  });

  tearDown(() async {
    await cubit.close();
    await db.close();
  });

  test('load: 48 products, 6 categories, ready', () {
    expect(cubit.state.status, CatalogStatus.ready);
    expect(cubit.state.visible.length, 48);
    expect(cubit.state.categories.length, 6);
  });

  test('pickCategory filters locally (لواصق = 8)', () {
    cubit.pickCategory('لواصق');
    expect(cubit.state.visible.length, 8);
    expect(cubit.state.visible.first.code, '229');
    cubit.pickCategory('');
    expect(cubit.state.visible.length, 48);
  });

  test('toggleWholesale keeps rows, flips strategy (no reload)', () {
    cubit.toggleWholesale(true);
    expect(cubit.state.visible.length, 48);
    expect(cubit.state.wholesale, isTrue);
    final p = cubit.state.visible.firstWhere((e) => e.code == '229');
    expect(cubit.state.strategy.price(p), 40.0);
    cubit.toggleWholesale(false);
    expect(cubit.state.strategy.price(p), 48.0);
  });

  test('search by name and code', () {
    cubit.search('229');
    expect(cubit.state.visible.map((p) => p.code), contains('229'));
    expect(cubit.state.visible.length, 1);
    cubit.search('شاليموه');
    expect(cubit.state.visible.length, 1);
    cubit.search('');
    expect(cubit.state.visible.length, 48);
  });
}
