import 'package:equatable/equatable.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/content/group_content_models.dart';

enum SearchStatus { initial, loading, ready, failure }

enum CatalogCompanyFilter { all, pack, supplies }

class SearchState extends Equatable {
  final SearchStatus status;
  final CatalogContent? content;
  final Map<String, BiText> companyNames;
  final String query;
  final CatalogCompanyFilter company;
  final List<CatalogHit> results;

  /// Technical failure detail (debug/parity only — the UI shows the
  /// localized groupLoadError line, never this).
  final String? failure;

  const SearchState({
    required this.status,
    this.content,
    this.companyNames = const {},
    this.query = '',
    this.company = CatalogCompanyFilter.all,
    this.results = const [],
    this.failure,
  });

  const SearchState.initial() : this(status: SearchStatus.initial);

  SearchState copyWith({
    SearchStatus? status,
    CatalogContent? content,
    Map<String, BiText>? companyNames,
    String? query,
    CatalogCompanyFilter? company,
    List<CatalogHit>? results,
    String? failure,
  }) => SearchState(
    status: status ?? this.status,
    content: content ?? this.content,
    companyNames: companyNames ?? this.companyNames,
    query: query ?? this.query,
    company: company ?? this.company,
    results: results ?? this.results,
    failure: failure,
  );

  @override
  List<Object?> get props => [
    status,
    content,
    companyNames,
    query,
    company,
    results,
    failure,
  ];
}
