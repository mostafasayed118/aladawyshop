import 'package:adawy_core/adawy_core.dart';

/// CATALOG-UX round 4 (2026-10-03): persists the retail/wholesale tier per
/// device — the worker who quotes wholesale all day should not re-toggle
/// every launch. Same fail-closed spirit as the sort store.
abstract class CatalogTierStore {
  /// The saved tier, or null (nothing saved / no store).
  Future<bool?> read();

  /// Persists [wholesale].
  Future<void> write(bool wholesale);
}

/// SHOP-PREFS: thin adapter over core's [PrefsStore] (CORE-BOOTSTRAP B1) —
/// key/type identity pinned by `test/shop_prefs_identity_test.dart`.
class SharedPrefsCatalogTierStore implements CatalogTierStore {
  const SharedPrefsCatalogTierStore();

  static const _key = 'adawy_catalog.wholesale';
  static final _prefs = SharedPrefsStore.ofBool(_key);

  @override
  Future<bool?> read() => _prefs.read();

  @override
  Future<void> write(bool wholesale) => _prefs.write(wholesale);
}
