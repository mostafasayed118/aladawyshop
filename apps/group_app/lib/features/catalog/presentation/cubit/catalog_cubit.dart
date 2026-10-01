import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/content/catalog_repository.dart';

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
      emit(state.copyWith(
        status: CatalogStatus.ready,
        content: content,
      ));
    } on FormatException catch (e) {
      emit(state.copyWith(
        status: CatalogStatus.failure,
        failure: e.message,
      ));
    }
  }
}

enum CatalogStatus { initial, loading, ready, failure }

class CatalogState extends Equatable {
  final CatalogStatus status;
  final CatalogContent? content;

  /// Technical failure detail (debug/parity only — the UI shows the
  /// localized groupLoadError line, never this).
  final String? failure;

  const CatalogState({
    required this.status,
    this.content,
    this.failure,
  });

  const CatalogState.initial() : this(status: CatalogStatus.initial);

  CatalogState copyWith({
    CatalogStatus? status,
    CatalogContent? content,
    String? failure,
  }) =>
      CatalogState(
        status: status ?? this.status,
        content: content ?? this.content,
        failure: failure,
      );

  @override
  List<Object?> get props => [status, content, failure];
}
