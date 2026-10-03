import 'package:shared_preferences/shared_preferences.dart';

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

/// SharedPreferences-backed [CatalogCategoryStore]. Single key — the shell
/// is single-tenant, so no per-company namespacing is needed.
class SharedPrefsCatalogCategoryStore implements CatalogCategoryStore {
  const SharedPrefsCatalogCategoryStore();

  static const _key = 'adawy_catalog.category';

  @override
  Future<String?> read() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_key);
    } catch (_) {
      // fail-closed: no prefs plugin (tests) — session-only category
      return null;
    }
  }

  @override
  Future<void> write(String category) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, category);
    } catch (_) {
      // fail-closed: nothing to persist into — session-only category
    }
  }
}
