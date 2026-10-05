import 'package:equatable/equatable.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// Catalog filter + search state — a pure value holder (shop-parity shape):
/// [copyWith] merges fields verbatim and never touches the product list;
/// the filtering/lowercasing live in [CatalogCubit].
/// `category == null` means "All".
class CatalogState extends Equatable {
  final ProductCategory? category;
  final String query;
  final List<PackProduct> results;

  // Not const on purpose: the default `results` comes from the non-const
  // mock catalog list.
  // ignore: avoid_non_const_constructors
  CatalogState({this.category, this.query = '', List<PackProduct>? results})
    : results = results ?? products;

  bool get isFiltered => category != null || query.isNotEmpty;

  CatalogState copyWith({
    ProductCategory? category,
    String? query,
    List<PackProduct>? results,
  }) => CatalogState(
    category: category ?? this.category,
    query: query ?? this.query,
    results: results ?? this.results,
  );

  @override
  List<Object?> get props => [category, query, results];
}
