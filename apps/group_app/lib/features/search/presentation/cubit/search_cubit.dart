import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/content/catalog_repository.dart';
import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/content/group_content_repository.dart';

import 'search_state.dart';

export 'search_state.dart';

/// Global product search (G3): free-text over both catalogs' names
/// (AR/EN, case-insensitive) + a company filter chip row. The query also
/// matches the raw category key. Company display names come from
/// GroupContent (names are content, not l10n).
class SearchCubit extends Cubit<SearchState> {
  final CatalogRepository _catalogRepo;
  final GroupContentRepository _groupRepo;

  SearchCubit(this._catalogRepo, this._groupRepo)
    : super(const SearchState.initial());

  Future<void> load() async {
    if (state.status == SearchStatus.ready) return;
    emit(state.copyWith(status: SearchStatus.loading));
    try {
      final results = await Future.wait([
        _catalogRepo.load(),
        _groupRepo.load(),
      ]);
      final catalog = results[0] as CatalogContent;
      final group = results[1] as GroupContent;
      final names = <String, BiText>{
        for (final c in group.companies) c.id: c.name,
      };
      final s = SearchState(
        status: SearchStatus.ready,
        content: catalog,
        companyNames: names,
        query: state.query,
        company: state.company,
        results: _hits(catalog, state.query, state.company),
      );
      emit(s);
    } on FormatException catch (e) {
      emit(state.copyWith(status: SearchStatus.failure, failure: e.message));
    }
  }

  void setQuery(String query) {
    final content = state.content;
    if (content == null) return;
    emit(
      state.copyWith(
        query: query,
        results: _hits(content, query, state.company),
      ),
    );
  }

  void setCompany(CatalogCompanyFilter company) {
    final content = state.content;
    if (content == null) return;
    emit(
      state.copyWith(
        company: company,
        results: _hits(content, state.query, company),
      ),
    );
  }

  static List<CatalogHit> _hits(
    CatalogContent content,
    String query,
    CatalogCompanyFilter company,
  ) {
    final q = query.trim().toLowerCase();
    return [
      for (final p in content.packProducts)
        if (_companyOk(company, p.companyId))
          CatalogHit(
            companyId: p.companyId,
            slug: p.slug,
            isShop: false,
            name: p.name,
            categoryKey: p.category,
            image: p.image,
          ),
      for (final s in content.shopItems)
        if (_companyOk(company, s.companyId))
          CatalogHit(
            companyId: s.companyId,
            slug: s.code,
            isShop: true,
            name: s.name,
            categoryKey: s.category,
            image: s.image,
          ),
    ].where((h) => _matches(h, q)).toList();
  }

  static bool _companyOk(CatalogCompanyFilter filter, String companyId) =>
      switch (filter) {
        CatalogCompanyFilter.all => true,
        CatalogCompanyFilter.pack => companyId == 'pack',
        CatalogCompanyFilter.supplies => companyId == 'supplies',
      };

  static bool _matches(CatalogHit hit, String q) {
    if (q.isEmpty) return true;
      return hit.name.ar.toLowerCase().contains(q) ||
          hit.name.en.toLowerCase().contains(q) ||
          hit.categoryKey.toLowerCase().contains(q);
  }
}

