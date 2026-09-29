import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// Catalog filter + search state. `category == null` means "All".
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

  CatalogState copyWith({ProductCategory? category, String? query}) {
    final cat = category ?? this.category;
    final q = (query ?? this.query).trim().toLowerCase();
    final filtered = products.where((p) {
      final matchesCat = cat == null || p.category == cat;
      if (!matchesCat) return false;
      if (q.isEmpty) return true;
      return p.nameAr.toLowerCase().contains(q) ||
          p.nameEn.toLowerCase().contains(q) ||
          p.descAr.toLowerCase().contains(q) ||
          p.descEn.toLowerCase().contains(q);
    }).toList();
    return CatalogState(category: cat, query: q, results: filtered);
  }

  @override
  List<Object?> get props => [category, query, results];
}

class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit() : super(CatalogState().copyWith());

  /// `null` means "All" — so we cannot go through `copyWith` (which treats
  /// an explicit null as "keep the old value").
  void filterBy(ProductCategory? category) =>
      emit(CatalogState(category: category, query: state.query).copyWith());
  void search(String query) => emit(state.copyWith(query: query));
  void reset() => emit(CatalogState(category: null, query: '').copyWith());
}
