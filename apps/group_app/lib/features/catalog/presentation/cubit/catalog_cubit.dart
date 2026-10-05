import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/content/catalog_repository.dart';

import 'catalog_state.dart';

export 'catalog_state.dart';

/// Loads the bundled catalogs once (G3) — same loading/ready/error contract
/// as HomeCubit/CompaniesCubit. Consumers: search screen, product detail
/// pages, home "our work" strip, company-detail product sections.
class CatalogCubit extends Cubit<CatalogState> {
  final CatalogRepository _repo;

  CatalogCubit(this._repo) : super(const CatalogState.initial());

  Future<void> load() async {
    if (state.status == CatalogStatus.ready) return;
    emit(state.copyWith(status: CatalogStatus.loading));
    try {
      final content = await _repo.load();
      emit(state.copyWith(status: CatalogStatus.ready, content: content));
    } on FormatException catch (e) {
      emit(state.copyWith(status: CatalogStatus.failure, failure: e.message));
    }
  }
}

