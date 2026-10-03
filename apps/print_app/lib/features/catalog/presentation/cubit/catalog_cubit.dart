import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
  PrintCatalogState({this.category, this.query = '', List<PrintProduct>? results})
    : results = results ?? printProducts;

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

class PrintCatalogCubit extends Cubit<PrintCatalogState> {
  PrintCatalogCubit() : super(PrintCatalogState());

  /// `null` means "All" — emitted directly, not through
  /// [PrintCatalogState.copyWith] (an explicit null there means "keep the
  /// old value").
  void filterBy(PrintCategory? category) => emit(
    PrintCatalogState(
      category: category,
      query: state.query,
      results: _filter(category, state.query),
    ),
  );

  void search(String query) {
    final q = query.trim().toLowerCase();
    emit(state.copyWith(query: q, results: _filter(state.category, q)));
  }

  void reset() => emit(PrintCatalogState());

  /// Recomputes the visible list over the full mock catalog. [query] is
  /// already trim()+lowercase() normalized (search normalizes before both
  /// the state write and this call).
  List<PrintProduct> _filter(PrintCategory? category, String query) =>
      printProducts.where((p) {
        if (category != null && p.category != category) return false;
        if (query.isEmpty) return true;
        return p.nameAr.toLowerCase().contains(query) ||
            p.nameEn.toLowerCase().contains(query) ||
            p.descAr.toLowerCase().contains(query) ||
            p.descEn.toLowerCase().contains(query);
      }).toList();
}
