import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

import 'catalog_state.dart';

export 'catalog_state.dart';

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
