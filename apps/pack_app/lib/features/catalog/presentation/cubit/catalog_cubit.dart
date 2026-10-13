import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

import 'catalog_state.dart';

export 'catalog_state.dart';

class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit() : super(CatalogState());

  /// `null` means "All"  emitted directly, not through [CatalogState.copyWith]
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
  /// the state write and this call). Matching logic = shared
  /// [catalogMatches] (adawy_core, REUSE-W2 A5).
  List<PackProduct> _filter(ProductCategory? category, String query) =>
      products
          .where(
            (p) => catalogMatches(
              activeCategory: category,
              productCategory: p.category,
              query: query,
              nameAr: p.nameAr,
              nameEn: p.nameEn,
              descAr: p.descAr,
              descEn: p.descEn,
            ),
          )
          .toList();
}
