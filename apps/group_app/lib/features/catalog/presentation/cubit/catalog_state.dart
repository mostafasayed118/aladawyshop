import 'package:equatable/equatable.dart';

import '../../../../shared/content/catalog_models.dart';

enum CatalogStatus { initial, loading, ready, failure }

class CatalogState extends Equatable {
  final CatalogStatus status;
  final CatalogContent? content;

  /// Technical failure detail (debug/parity only — the UI shows the
  /// localized groupLoadError line, never this).
  final String? failure;

  const CatalogState({required this.status, this.content, this.failure});

  const CatalogState.initial() : this(status: CatalogStatus.initial);

  CatalogState copyWith({
    CatalogStatus? status,
    CatalogContent? content,
    String? failure,
  }) => CatalogState(
    status: status ?? this.status,
    content: content ?? this.content,
    failure: failure,
  );

  @override
  List<Object?> get props => [status, content, failure];
}
