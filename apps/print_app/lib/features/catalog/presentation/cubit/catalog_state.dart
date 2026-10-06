import 'package:equatable/equatable.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/print_models.dart';

/// Catalog filter + search state — a pure value holder (shop-parity shape):
/// [copyWith] merges fields verbatim and never touches the product list;
/// the filtering/lowercasing live in [PrintCatalogCubit].
/// `category == null` means "All".
class PrintCatalogState extends Equatable {
  final PrintCategory? category;
  final String query;
  final List<PrintProduct> results;

  // Not const on purpose: the default `results` comes from the non-const
  // mock catalog list.
  // ignore: avoid_non_const_constructors
  PrintCatalogState({
    this.category,
    this.query = '',
    List<PrintProduct>? results,
  }) : results = results ?? printProducts;

  bool get isFiltered => category != null || query.isNotEmpty;

  PrintCatalogState copyWith({
    PrintCategory? category,
    String? query,
    List<PrintProduct>? results,
  }) => PrintCatalogState(
    category: category ?? this.category,
    query: query ?? this.query,
    results: results ?? this.results,
  );

  @override
  List<Object?> get props => [category, query, results];
}
