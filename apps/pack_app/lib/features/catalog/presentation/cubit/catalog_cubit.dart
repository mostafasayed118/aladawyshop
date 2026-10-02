import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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

class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit() : super(CatalogState());

  /// `null` means "All" — emitted directly, not through [CatalogState.copyWith]
  /// (an explicit null there means "keep the old value").
  void filterBy(ProductCategory? category) => emit(
    CatalogState(
      category: category,
      query: state.query,
      results: _filter(category, state.query),
    ),
  );

  void search(String query) {
    final q = query.trim().toLowerCase();
    emit(state.copyWith(query: q, results: _filter(state.category, q)));
  }

  void reset() => emit(CatalogState());

  /// Recomputes the visible list over the full mock catalog. [query] is
  /// already trim()+lowercase() normalized (search normalizes before both
  /// the state write and this call).
  List<PackProduct> _filter(ProductCategory? category, String query) =>
      products.where((p) {
        if (category != null && p.category != category) return false;
        if (query.isEmpty) return true;
        return p.nameAr.toLowerCase().contains(query) ||
            p.nameEn.toLowerCase().contains(query) ||
            p.descAr.toLowerCase().contains(query) ||
            p.descEn.toLowerCase().contains(query);
      }).toList();
}
