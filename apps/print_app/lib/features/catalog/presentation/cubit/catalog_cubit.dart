import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/print_models.dart';

import 'catalog_state.dart';

export 'catalog_state.dart';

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
