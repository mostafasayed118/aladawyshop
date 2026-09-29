import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/shared/domain/pricing.dart';

enum CatalogStatus { initial, loading, ready, failure }

/// Catalog state. Filtering/search/tier-switch are LOCAL recomputes over the
/// loaded rows — the repository is hit once per [load] (instant toggle, no
/// reload). `category == ''` means all (label via `str.all`, never hardcoded).
class CatalogState extends Equatable {
  final CatalogStatus status;
  final List<Product> visible;
  final List<String> categories;
  final String category;
  final bool wholesale;
  final String query;

  const CatalogState({
    this.status = CatalogStatus.initial,
    this.visible = const [],
    this.categories = const [],
    this.category = '',
    this.wholesale = false,
    this.query = '',
  });

  PriceStrategy get strategy => wholesale ? WholesaleStrategy() : RetailStrategy();

  @override
  List<Object?> get props => [status, visible, categories, category, wholesale, query];
}

class CatalogCubit extends Cubit<CatalogState> {
  final ProductRepository repo;
  List<Product> _all = [];

  CatalogCubit({required this.repo}) : super(const CatalogState());

  Future<void> load() async {
    emit(const CatalogState(status: CatalogStatus.loading));
    try {
      _all = await repo.all();
      final cats = _all.map((p) => p.category).toSet().toList()..sort();
      emit(CatalogState(
        status: CatalogStatus.ready,
        visible: _all,
        categories: cats,
        category: state.category,
        wholesale: state.wholesale,
        query: state.query,
      ));
      _apply();
    } catch (_) {
      emit(const CatalogState(status: CatalogStatus.failure));
    }
  }

  void pickCategory(String c) {
    emit(_copy(category: c));
    _apply();
  }

  void toggleWholesale(bool v) {
    emit(_copy(wholesale: v));
    _apply();
  }

  void search(String q) {
    emit(_copy(query: q));
    _apply();
  }

  CatalogState _copy({String? category, bool? wholesale, String? query}) => CatalogState(
        status: state.status,
        visible: state.visible,
        categories: state.categories,
        category: category ?? state.category,
        wholesale: wholesale ?? state.wholesale,
        query: query ?? state.query,
      );

  void _apply() {
    final q = state.query.trim();
    final visible = _all.where((p) {
      if (state.category.isNotEmpty && p.category != state.category) return false;
      if (q.isNotEmpty) {
        final hay = '${p.nameAr} ${p.nameEn} ${p.code}';
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    emit(CatalogState(
      status: state.status,
      visible: visible,
      categories: state.categories,
      category: state.category,
      wholesale: state.wholesale,
      query: state.query,
    ));
  }
}
