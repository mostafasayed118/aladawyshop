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

  PriceStrategy get strategy =>
      wholesale ? WholesaleStrategy() : RetailStrategy();

  /// TASK 34-P6: standard state contract — copyWith for every shop cubit
  /// state (failure rides `status`, as before).
  CatalogState copyWith({
    CatalogStatus? status,
    List<Product>? visible,
    List<String>? categories,
    String? category,
    bool? wholesale,
    String? query,
  }) =>
      CatalogState(
        status: status ?? this.status,
        visible: visible ?? this.visible,
        categories: categories ?? this.categories,
        category: category ?? this.category,
        wholesale: wholesale ?? this.wholesale,
        query: query ?? this.query,
      );

  @override
  List<Object?> get props => [
    status,
    visible,
    categories,
    category,
    wholesale,
    query,
  ];
}

class CatalogCubit extends Cubit<CatalogState> {
  final ProductRepository repo;
  List<Product> _all = [];

  CatalogCubit({required this.repo}) : super(const CatalogState());

  /// TASK 34-P5 seam: the detail page resolves its row through THIS cubit —
  /// pages never touch `sl<ProductRepository>` directly. Same query as
  /// before (by store code), one indirection added.
  Future<Product?> byCode(String code) => repo.byCode(code);

  /// TASK 34-P5 seam: the receipt page's shelf join reads through THIS
  /// cubit (was `sl<ProductRepository>().all()` in the page).
  Future<List<Product>> allProducts() => repo.all();

  Future<void> load() async {
    final prev = state;
    emit(const CatalogState(status: CatalogStatus.loading));
    try {
      _all = await repo.all();
      final cats = _all.map((p) => p.category).toSet().toList()..sort();
      // Single ready emit with the preserved filters applied (was: ready
      // emit + _apply emit back-to-back on every load).
      final text = prev.query.trim();
      final visible = _all.where((p) {
        if (prev.category.isNotEmpty && p.category != prev.category) {
          return false;
        }
        if (text.isNotEmpty) {
          final hay = '${p.nameAr} ${p.nameEn} ${p.code}';
          if (!hay.contains(text)) return false;
        }
        return true;
      }).toList();
      emit(
        CatalogState(
          status: CatalogStatus.ready,
          visible: visible,
          categories: cats,
          category: prev.category,
          wholesale: prev.wholesale,
          query: prev.query,
        ),
      );
    } catch (_) {
      emit(const CatalogState(status: CatalogStatus.failure));
    }
  }

  // 6.6: one emit per action — the old copy-then-apply emitted twice per
  // keystroke and rebuilt the whole CustomScrollView + 53 images per char.
  void pickCategory(String c) => _apply(category: c);

  void toggleWholesale(bool v) => _apply(wholesale: v);

  void search(String q) => _apply(query: q);

  void _apply({String? category, bool? wholesale, String? query}) {
    final cat = category ?? state.category;
    final tier = wholesale ?? state.wholesale;
    final text = (query ?? state.query).trim();
    final visible = _all.where((p) {
      if (cat.isNotEmpty && p.category != cat) return false;
      if (text.isNotEmpty) {
        final hay = '${p.nameAr} ${p.nameEn} ${p.code}';
        if (!hay.contains(text)) return false;
      }
      return true;
    }).toList();
    // 6.6: one emit per action — the old copy-then-apply emitted twice per
    // keystroke and rebuilt the whole CustomScrollView + 53 images per char.
    emit(
      state.copyWith(
        visible: visible,
        category: cat,
        wholesale: tier,
        query: query ?? state.query,
      ),
    );
  }
}
