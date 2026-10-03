import 'package:adawy_core/adawy_core.dart';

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

/// SHOP-PREFS: thin adapter over core's [PrefsStore] (CORE-BOOTSTRAP B1) —
/// key/type identity pinned by `test/shop_prefs_identity_test.dart`.
class SharedPrefsCatalogSortStore implements CatalogSortStore {
  const SharedPrefsCatalogSortStore();

  static const _key = 'adawy_catalog.sort';
  static final _prefs = SharedPrefsStore.ofInt(_key);

  @override
  Future<int?> read() => _prefs.read();

  @override
  Future<void> write(int index) => _prefs.write(index);
}
