import 'package:shared_preferences/shared_preferences.dart';

/// CATALOG-UX round 2 (2026-10-03): persists the catalog sort choice per
/// device. Same fail-closed spirit as the coach-mark store: an unavailable
/// store (widget tests, plugin-less environments) never blocks the UI —
/// persistence silently degrades to session-only.
abstract class CatalogSortStore {
  /// The saved `CatalogSort.index`, or null (nothing saved / no store).
  Future<int?> read();

  /// Persists [index] (`CatalogSort.index`).
  Future<void> write(int index);
}

/// SharedPreferences-backed [CatalogSortStore]. Single key — the shell is
/// single-tenant, so no per-company namespacing is needed.
class SharedPrefsCatalogSortStore implements CatalogSortStore {
  const SharedPrefsCatalogSortStore();

  static const _key = 'adawy_catalog.sort';

  @override
  Future<int?> read() async {
    try {
      return (await SharedPreferences.getInstance()).getInt(_key);
    } catch (_) {
      // fail-closed: no prefs plugin (tests) — session-only sort
      return null;
    }
  }

  @override
  Future<void> write(int index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, index);
    } catch (_) {
      // fail-closed: nothing to persist into — session-only sort
    }
  }
}
