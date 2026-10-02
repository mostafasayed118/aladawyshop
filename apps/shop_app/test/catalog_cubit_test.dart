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
    cubit = CatalogCubit(
      repo: ProductRepository(db: db, company: supplies),
    );
    await cubit.load();
  });

  tearDown(() async {
    await cubit.close();
    await db.close();
  });

  test('load: 53 products, 6 categories, ready', () {
    expect(cubit.state.status, CatalogStatus.ready);
    expect(cubit.state.visible.length, demoSeedProductCount);
    expect(demoSeedProductCount, 53);
    expect(cubit.state.categories.length, 6);
  });

  test('pickCategory filters locally (لواصق = 4)', () {
    cubit.pickCategory('لواصق');
    expect(cubit.state.visible.length, 4);
    // bestsellers lead the shelf (site's الأنسب order): 229 first.
    expect(cubit.state.visible.first.code, '229');
    cubit.pickCategory('');
    expect(cubit.state.visible.length, demoSeedProductCount);
  });

  test('toggleWholesale keeps rows, flips strategy (no reload)', () {
    cubit.toggleWholesale(true);
    expect(cubit.state.visible.length, demoSeedProductCount);
    expect(cubit.state.wholesale, isTrue);
    final p = cubit.state.visible.firstWhere((e) => e.code == '229');
    expect(cubit.state.strategy.price(p), 38.0);
    cubit.toggleWholesale(false);
    expect(cubit.state.strategy.price(p), 40.0);
  });

  test('search by name and code', () {
    cubit.search('229');
    expect(cubit.state.visible.map((p) => p.code), contains('229'));
    expect(cubit.state.visible.length, 1);
    cubit.search('شاليموه');
    expect(cubit.state.visible.length, 1);
    cubit.search('');
    expect(cubit.state.visible.length, demoSeedProductCount);
  });

  test('TASK 34-P6: copyWith overrides only the given fields', () {
    final s = cubit.state;
    final next = s.copyWith(
      status: CatalogStatus.failure,
      wholesale: true,
      query: '229',
    );
    // Overridden fields carry the new values...
    expect(next.status, CatalogStatus.failure);
    expect(next.wholesale, isTrue);
    expect(next.query, '229');
    // ...everything else is preserved verbatim.
    expect(next.visible, same(s.visible));
    expect(next.categories, same(s.categories));
    expect(next.category, s.category);
    // The original state is untouched (immutable contract).
    expect(s.status, CatalogStatus.ready);
    expect(s.wholesale, isFalse);
    expect(s.query, isEmpty);
  });
}
