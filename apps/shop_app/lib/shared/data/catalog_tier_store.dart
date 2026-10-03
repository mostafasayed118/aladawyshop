import 'package:shared_preferences/shared_preferences.dart';

/// CATALOG-UX round 4 (2026-10-03): persists the retail/wholesale tier per
/// device — the worker who quotes wholesale all day should not re-toggle
/// every launch. Same fail-closed spirit as the sort store.
abstract class CatalogTierStore {
  /// The saved tier, or null (nothing saved / no store).
  Future<bool?> read();

  /// Persists [wholesale].
  Future<void> write(bool wholesale);
}

/// SharedPreferences-backed [CatalogTierStore]. Single key — the shell is
/// single-tenant, so no per-company namespacing is needed.
class SharedPrefsCatalogTierStore implements CatalogTierStore {
  const SharedPrefsCatalogTierStore();

  static const _key = 'adawy_catalog.wholesale';

  @override
  Future<bool?> read() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key);
    } catch (_) {
      // fail-closed: no prefs plugin (tests) — session-only tier
      return null;
    }
  }

  @override
  Future<void> write(bool wholesale) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, wholesale);
    } catch (_) {
      // fail-closed: nothing to persist into — session-only tier
    }
  }
}
