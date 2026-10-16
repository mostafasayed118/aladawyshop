import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/shared/data/catalog_category_store.dart';
import 'package:shop_app/shared/data/catalog_sort_store.dart';
import 'package:shop_app/shared/data/catalog_tier_store.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';
import 'package:shop_app/shared/utils/search_highlight.dart';

/// T8 gate: one load, local filter/search/tier-switch (no repo reload).
void main() {
  late AppDatabase db;
  late CatalogCubit cubit;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    cubit = CatalogCubit(
      repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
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
    // PAGING: a fresh load starts on page 1 of the 20-row pages.
    expect(cubit.state.shownCount, CatalogCubit.kPageSize);
  });

  test('PAGING: loadMore pages 20 -> 40 -> 53, then holds at the end', () {
    expect(cubit.state.shownCount, 20);
    cubit.loadMore();
    expect(cubit.state.shownCount, 40);
    cubit.loadMore();
    expect(cubit.state.shownCount, demoSeedProductCount);
    // At the end the trigger may fire again (short last page)  no-op.
    cubit.loadMore();
    expect(cubit.state.shownCount, demoSeedProductCount);
  });

  test('PAGING: any filter change restarts the shelf on page 1', () {
    cubit.loadMore();
    expect(cubit.state.shownCount, 40);
    cubit.pickCategory('لواصق');
    expect(cubit.state.visible.length, 4);
    // 4 < page size: everything is on page 1 and loadMore stays a no-op.
    expect(cubit.state.shownCount, CatalogCubit.kPageSize);
    cubit.loadMore();
    expect(cubit.state.shownCount, CatalogCubit.kPageSize);
    // Back to the full shelf: still page 1, not the 40 we left.
    cubit.pickCategory('');
    expect(cubit.state.visible.length, demoSeedProductCount);
    expect(cubit.state.shownCount, CatalogCubit.kPageSize);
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

  test('CATALOG-UX round 2: search folds Arabic variants', () {
    // 'اكياس' without the hamza must still match 'أكياس …' rows (354).
    cubit.search('اكياس');
    expect(cubit.state.visible.map((p) => p.code), contains('354'));
    // Gibberish still yields the empty shelf (no false positives from the
    // folding).
    cubit.search('كسكسكس');
    expect(cubit.state.visible, isEmpty);
  });

  test('CATALOG-UX round 2: categoryCounts mirrors the loaded shelf', () {
    final counts = cubit.categoryCounts;
    expect(counts.values.fold(0, (a, b) => a + b), demoSeedProductCount);
    expect(counts['لواصق'], 4);
  });

  test(
    'CATALOG-UX round 2: saved sort seeds the first load; writes persist',
    () async {
      final store = _FakeSortStore(2); // 2 = priceDesc
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        sortStore: store,
      );
      await seeded.load();
      expect(seeded.state.sort, CatalogSort.priceDesc);
      // The saved order actually orders the shelf (desc = max first).
      final prices = seeded.state.visible.map((p) => p.retailPrice).toList();
      expect(prices, equals([...prices]..sort((a, b) => b.compareTo(a))));

      // An in-session pick persists through the store (fire-and-forget write).
      seeded.setSort(CatalogSort.bestSellers);
      expect(seeded.state.sort, CatalogSort.bestSellers);
      expect(store.written, CatalogSort.bestSellers.index);
      await seeded.close();
    },
  );

  test(
    'CATALOG-UX round 2: in-session sort wins over a stale saved one',
    () async {
      final store = _FakeSortStore(0); // 0 = defaultOrder
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        sortStore: store,
      );
      seeded.setSort(CatalogSort.priceAsc); // chosen BEFORE any load
      await seeded.load();
      expect(seeded.state.sort, CatalogSort.priceAsc);
      await seeded.close();
    },
  );

  test(
    'CATALOG-UX round 4: saved tier seeds the first load; writes persist',
    () async {
      final store = _FakeTierStore(true);
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        tierStore: store,
      );
      await seeded.load();
      expect(seeded.state.wholesale, isTrue);
      expect(seeded.state.strategy, isA<WholesaleStrategy>());

      // An in-session toggle persists through the store (fire-and-forget).
      seeded.toggleWholesale(false);
      expect(seeded.state.wholesale, isFalse);
      expect(store.written, isFalse);
      await seeded.close();
    },
  );

  test(
    'CATALOG-UX round 8: saved category seeds the first load; writes persist',
    () async {
      final store = _FakeCategoryStore('لواصق');
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        categoryStore: store,
      );
      await seeded.load();
      expect(seeded.state.category, 'لواصق');
      expect(seeded.state.visible, everyElement((p) => p.category == 'لواصق'));

      // An in-session pick persists through the store (fire-and-forget).
      seeded.pickCategory('');
      expect(seeded.state.category, isEmpty);
      expect(store.written, isEmpty);
      await seeded.close();
    },
  );

  test(
    'CATALOG-UX round 8: a stale saved category never blanks the shelf',
    () async {
      final store = _FakeCategoryStore('فئة مش موجودة في السييد');
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        categoryStore: store,
      );
      await seeded.load();
      // Unknown key ignored → the FULL shelf, not an empty one.
      expect(seeded.state.category, isEmpty);
      expect(seeded.state.visible.length, demoSeedProductCount);
      await seeded.close();
    },
  );

  test(
    'CATALOG-UX round 8: in-session category wins over a stale saved one',
    () async {
      final store = _FakeCategoryStore('لواصق');
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        categoryStore: store,
      );
      seeded.pickCategory('أكياس'); // chosen BEFORE any load
      await seeded.load();
      expect(seeded.state.category, 'أكياس');
      await seeded.close();
    },
  );

  test(
    'CATALOG-UX round 4: in-session tier wins over a stale saved one',
    () async {
      final store = _FakeTierStore(true);
      final seeded = CatalogCubit(
        repo: ProductRepository(db: db, company: CompanyConfig('supplies')),
        tierStore: store,
      );
      seeded.toggleWholesale(false); // chosen BEFORE any load
      await seeded.load();
      expect(seeded.state.wholesale, isFalse);
      await seeded.close();
    },
  );

  test('helper: matchRange folds hamza/diacritics and maps raw indices', () {
    expect(matchRange('أكياس زيبر', 'اكياس'), isNotNull);
    expect(matchRange('مَكْتُوب', 'مكتوب'), isNotNull);
    expect(matchRange('Glass Cup', 'glass'), isNotNull);
    expect(matchRange('أكياس', 'زجاج'), isNull);
    final (start, end) = matchRange('أكياس زيبر', 'زيبر')!;
    // The range slices the RAW string (starts on the matched characters).
    expect('أكياس زيبر'.substring(start, end), 'زيبر');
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
    expect(next.shownCount, s.shownCount);
    // The original state is untouched (immutable contract).
    expect(s.status, CatalogStatus.ready);
    expect(s.wholesale, isFalse);
    expect(s.query, isEmpty);
  });
}

/// CATALOG-UX round 2: minimal in-memory sort store for the persistence
/// contract (read seeds the load, write captures the pick).
class _FakeSortStore implements CatalogSortStore {
  _FakeSortStore(this.savedRead);
  final int? savedRead;
  int? written;

  @override
  Future<int?> read() async => savedRead;

  @override
  Future<void> write(int index) async => written = index;
}

/// CATALOG-UX round 4: same contract for the wholesale tier.
class _FakeTierStore implements CatalogTierStore {
  _FakeTierStore(this.savedRead);
  final bool? savedRead;
  bool? written;

  @override
  Future<bool?> read() async => savedRead;

  @override
  Future<void> write(bool wholesale) async => written = wholesale;
}

/// CATALOG-UX round 8: same contract for the category filter.
class _FakeCategoryStore implements CatalogCategoryStore {
  _FakeCategoryStore(this.savedRead);
  final String? savedRead;
  String? written;

  @override
  Future<String?> read() async => savedRead;

  @override
  Future<void> write(String category) async => written = category;
}
