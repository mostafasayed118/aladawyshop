import 'package:adawy_core/adawy_core.dart';

/// CATALOG-UX round 8 (2026-10-03): persists the chosen category filter per
/// device — the worker filtering to one shelf every launch should not
/// re-pick it. Same fail-closed spirit as the sort/tier stores. The value
/// is the raw category key (seed AR string); a saved key that no longer
/// exists in the loaded catalog is ignored by the cubit.
abstract class CatalogCategoryStore {
  /// The saved category key, or null (nothing saved / no store).
  Future<String?> read();

  /// Persists [category] ('' = all).
  Future<void> write(String category);
}

/// SHOP-PREFS: thin adapter over core's [PrefsStore] (CORE-BOOTSTRAP B1) —
/// key/type identity pinned by `test/shop_prefs_identity_test.dart`.
class SharedPrefsCatalogCategoryStore implements CatalogCategoryStore {
  const SharedPrefsCatalogCategoryStore();

  static const _key = 'adawy_catalog.category';
  static final _prefs = SharedPrefsStore.ofString(_key);

  @override
  Future<String?> read() => _prefs.read();

  @override
  Future<void> write(String category) => _prefs.write(category);
}
