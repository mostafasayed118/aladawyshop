import 'package:equatable/equatable.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

enum CatalogStatus { initial, loading, ready, failure }

/// CATALOG-UX (2026-10-03): shelf sort. All orders are LOCAL recomputes over
/// the loaded rows (like filter/tier)  switching never reloads.
enum CatalogSort { defaultOrder, priceAsc, priceDesc, bestSellers }

/// Catalog state. Filtering/search/tier-switch are LOCAL recomputes over the
/// loaded rows  the repository is hit once per [load] (instant toggle, no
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

  /// TASK 34-P6: standard state contract  copyWith for every shop cubit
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
