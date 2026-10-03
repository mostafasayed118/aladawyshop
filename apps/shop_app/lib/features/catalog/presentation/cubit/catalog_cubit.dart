import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/shared/data/catalog_category_store.dart';
import 'package:shop_app/shared/data/catalog_sort_store.dart';
import 'package:shop_app/shared/data/catalog_tier_store.dart';
import 'package:shop_app/shared/domain/pricing.dart';
import 'package:shop_app/shared/utils/search_highlight.dart';

enum CatalogStatus { initial, loading, ready, failure }

/// CATALOG-UX (2026-10-03): shelf sort. All orders are LOCAL recomputes over
/// the loaded rows (like filter/tier) — switching never reloads.
enum CatalogSort { defaultOrder, priceAsc, priceDesc, bestSellers }

/// Catalog state. Filtering/search/tier-switch are LOCAL recomputes over the
/// loaded rows — the repository is hit once per [load] (instant toggle, no
/// reload). `category == ''` means all (label via `str.all`, never hardcoded).
class CatalogState extends Equatable {
  final CatalogStatus status;
  final List<Product> visible;
  final List<String> categories;
  final String category;
  final bool wholesale;
  final String query;
  final CatalogSort sort;

  /// PAGING (2026-10-06): how many of [visible] the grid currently renders.
  /// The grid draws `visible.take(shownCount)`; `loadMore` extends it one
  /// page at a time. Every `load()` / filter change resets it to page 1.
  final int shownCount;

  const CatalogState({
    this.status = CatalogStatus.initial,
    this.visible = const [],
    this.categories = const [],
    this.category = '',
    this.wholesale = false,
    this.query = '',
    this.sort = CatalogSort.defaultOrder,
    this.shownCount = 0,
  });

  PriceStrategy get strategy =>
      wholesale ? WholesaleStrategy() : RetailStrategy();

  /// TASK 34-P6: standard state contract — copyWith for every shop cubit
  /// state (failure rides `status`, as before).
  CatalogState copyWith({
    CatalogStatus? status,
    List<Product>? visible,
    List<String>? categories,
    String? category,
    bool? wholesale,
    String? query,
    CatalogSort? sort,
    int? shownCount,
  }) => CatalogState(
    status: status ?? this.status,
    visible: visible ?? this.visible,
    categories: categories ?? this.categories,
    category: category ?? this.category,
    wholesale: wholesale ?? this.wholesale,
    query: query ?? this.query,
    sort: sort ?? this.sort,
    shownCount: shownCount ?? this.shownCount,
  );

  @override
  List<Object?> get props => [
    status,
    visible,
    categories,
    category,
    wholesale,
    query,
    sort,
    shownCount,
  ];
}

class CatalogCubit extends Cubit<CatalogState> {
  /// PAGING (2026-10-06): the shelf renders in chunks of [kPageSize] rows —
  /// infinite scroll. [CatalogState.visible] stays the FULL filtered list
  /// (counts/search unchanged); `shownCount` caps what the grid draws and
  /// resets to page 1 on every load + filter change.
  static const int kPageSize = 20;

  final ProductRepository repo;

  /// CATALOG-UX round 2: persists the sort choice per device (null = the
  /// store is absent — widget tests / plugin-less envs — and the sort is
  /// session-only; fail-closed, never blocking).
  final CatalogSortStore? sortStore;

  /// CATALOG-UX round 4: persists the wholesale tier per device, same
  /// fail-closed contract as [sortStore].
  final CatalogTierStore? tierStore;

  /// CATALOG-UX round 8: persists the chosen category per device, same
  /// fail-closed contract as [sortStore].
  final CatalogCategoryStore? categoryStore;

  List<Product> _all = [];

  /// CATALOG-UX round 4: set once the user toggles the tier this session —
  /// an in-session choice always wins over the persisted one (same rule as
  /// the sort seed).
  bool _tierTouched = false;

  /// CATALOG-UX round 8: same rule for the category seed.
  bool _categoryTouched = false;

  CatalogCubit({
    required this.repo,
    this.sortStore,
    this.tierStore,
    this.categoryStore,
  }) : super(const CatalogState());

  /// TASK 34-P5 seam: the detail page resolves its row through THIS cubit —
  /// pages never touch `sl<ProductRepository>` directly. Same query as
  /// before (by store code), one indirection added.
  Future<Product?> byCode(String code) => repo.byCode(code);

  /// TASK 34-P5 seam: the receipt page's shelf join reads through THIS
  /// cubit (was `sl<ProductRepository>().all()` in the page).
  Future<List<Product>> allProducts() => repo.all();

  /// CATALOG-UX round 2: same-category siblings for the detail page — the
  /// loaded shelf when present (instant), a repo hit on the deep-link path
  /// (the cubit may never have loaded). Current row excluded, capped for
  /// the horizontal row.
  Future<List<Product>> related(String code) async {
    final p = await byCode(code);
    if (p == null) return const [];
    final rows = _all.isNotEmpty ? _all : await repo.all();
    return rows
        .where((x) => x.category == p.category && x.code != p.code)
        .take(12)
        .toList();
  }

  /// CATALOG-UX round 2: per-category counts for the filter chips — data
  /// derived from the loaded rows, no extra query.
  Map<String, int> get categoryCounts {
    final counts = <String, int>{};
    for (final p in _all) {
      counts[p.category] = (counts[p.category] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> load() async {
    final prev = state;
    emit(const CatalogState(status: CatalogStatus.loading));
    try {
      _all = await repo.all();
      final cats = _all.map((p) => p.category).toSet().toList()..sort();
      // CATALOG-UX round 2: the FIRST load seeds the saved sort (per
      // device); an in-session choice always wins over it.
      final saved = await sortStore?.read();
      final order =
          prev.sort != CatalogSort.defaultOrder || saved == null
              ? prev.sort
              : CatalogSort.values[saved.clamp(0, CatalogSort.values.length - 1)];
      // CATALOG-UX round 4: the persisted tier seeds the FIRST load only —
      // an in-session toggle always wins.
      final savedTier = _tierTouched ? null : await tierStore?.read();
      final tier = prev.wholesale || savedTier == null
          ? prev.wholesale
          : savedTier;
      // CATALOG-UX round 8: the persisted category seeds the FIRST load —
      // an in-session pick always wins; a saved key that no longer exists
      // in the loaded catalog is ignored (stale seed, never a blank shelf).
      final savedCat = _categoryTouched ? null : await categoryStore?.read();
      final category = prev.category.isNotEmpty
          ? prev.category
          : (savedCat != null && cats.contains(savedCat) ? savedCat : '');
      // CATALOG-UX round 2: search folds Arabic variants — 'اكياس' (no
      // hamza) matches 'أكياس', diacritics never hide a row. The query is
      // normalized once per pass, not per row.
      final text = prev.query.trim();
      final needle = normalizeSearchText(text);
      final visible = _all.where((p) {
        // Round 8: filter by the RESOLVED category (seeded this pass), not
        // the previous state's — a persisted seed must shape the shelf too.
        if (category.isNotEmpty && p.category != category) {
          return false;
        }
        if (needle.isNotEmpty) {
          final hay = normalizeSearchText('${p.nameAr} ${p.nameEn} ${p.code}');
          if (!hay.contains(needle)) return false;
        }
        return true;
      }).toList();
      emit(
        CatalogState(
          status: CatalogStatus.ready,
          visible: _sorted(
            visible,
            order,
            tier,
          ),
          categories: cats,
          category: category,
          wholesale: tier,
          query: prev.query,
          sort: order,
          // PAGING: a fresh load always starts on page 1.
          shownCount: kPageSize,
        ),
      );
    } catch (_) {
      emit(const CatalogState(status: CatalogStatus.failure));
    }
  }

  /// PAGING: reveal the next chunk when the grid's scroll reaches the end.
  /// No-op once the whole filtered list is on screen (the last, shorter page
  /// may still sit below the fold, so the trigger can fire again harmlessly).
  void loadMore() {
    if (state.shownCount >= state.visible.length) return;
    // The final page is usually shorter than [kPageSize] (53 = 20+20+13) —
    // cap at the end so the state never claims rows that do not exist.
    final next = state.shownCount + kPageSize;
    emit(
      state.copyWith(
        shownCount: next > state.visible.length ? state.visible.length : next,
      ),
    );
  }

  // 6.6: one emit per action — the old copy-then-apply emitted twice per
  // keystroke and rebuilt the whole CustomScrollView + 53 images per char.
  /// CATALOG-UX round 8: the category pick persists per device (fire-and-
  /// forget, same as the sort) — the filtered shelf survives restarts.
  void pickCategory(String c) {
    _categoryTouched = true;
    _apply(category: c);
    unawaited(categoryStore?.write(c));
  }

  /// CATALOG-UX round 4: the tier choice persists per device (fire-and-
  /// forget, same as the sort) — the worker's wholesale mode survives
  /// restarts; an in-session toggle still wins on the next load.
  void toggleWholesale(bool v) {
    _tierTouched = true;
    _apply(wholesale: v);
    unawaited(tierStore?.write(v));
  }

  void search(String q) => _apply(query: q);

  /// CATALOG-UX: sort change — a local recompute that resets paging (a new
  /// order is a new shelf, page 1 again) and persists the choice per device
  /// (fire-and-forget; a dead store never blocks the UI).
  void setSort(CatalogSort s) {
    _apply(sort: s);
    unawaited(sortStore?.write(s.index));
  }

  void _apply({String? category, bool? wholesale, String? query, CatalogSort? sort}) {
    final cat = category ?? state.category;
    final tier = wholesale ?? state.wholesale;
    final text = (query ?? state.query).trim();
    final needle = normalizeSearchText(text);
    final order = sort ?? state.sort;
    final visible = _all.where((p) {
      if (cat.isNotEmpty && p.category != cat) return false;
      if (needle.isNotEmpty) {
        final hay = normalizeSearchText('${p.nameAr} ${p.nameEn} ${p.code}');
        if (!hay.contains(needle)) return false;
      }
      return true;
    }).toList();
    // 6.6: one emit per action — the old copy-then-apply emitted twice per
    // keystroke and rebuilt the whole CustomScrollView + 53 images per char.
    // PAGING: a new filter is a new shelf — restart the infinite scroll on
    // page 1 so the user isn't stranded mid-list with a shrunken result.
    emit(
      state.copyWith(
        visible: _sorted(visible, order, tier),
        category: cat,
        wholesale: tier,
        query: query ?? state.query,
        sort: order,
        shownCount: kPageSize,
      ),
    );
  }

  /// CATALOG-UX: deterministic ordering. Dart's `List.sort` is UNSTABLE —
  /// equal prices (fóil 60/60) would scramble shelf order between rebuilds,
  /// so every comparator breaks ties by the ORIGINAL shelf index.
  List<Product> _sorted(List<Product> rows, CatalogSort sort, bool wholesale) {
    if (sort == CatalogSort.defaultOrder) return rows;
    double price(Product p) =>
        wholesale ? (p.wholesalePrice ?? p.retailPrice) : p.retailPrice;
    final int Function(Product, Product) cmp = switch (sort) {
      CatalogSort.priceAsc => (a, b) => price(a).compareTo(price(b)),
      CatalogSort.priceDesc => (a, b) => price(b).compareTo(price(a)),
      CatalogSort.bestSellers => (a, b) =>
          (b.bestSeller ? 1 : 0).compareTo(a.bestSeller ? 1 : 0),
      CatalogSort.defaultOrder => (_, _) => 0,
    };
    final indexed = [for (var i = 0; i < rows.length; i++) (i, rows[i])];
    indexed.sort((x, y) {
      final r = cmp(x.$2, y.$2);
      return r != 0 ? r : x.$1.compareTo(y.$1);
    });
    return [for (final e in indexed) e.$2];
  }
}
