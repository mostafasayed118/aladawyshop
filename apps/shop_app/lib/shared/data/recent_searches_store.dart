import 'package:shared_preferences/shared_preferences.dart';

/// CATALOG-UX round 7 (2026-10-03): the last successful searches persist
/// per device — the worker re-searching the same weekly items taps a chip
/// instead of re-typing. Same fail-closed spirit as the tier store.
abstract class RecentSearchesStore {
  /// The saved searches, newest first (max [_maxEntries]).
  Future<List<String>> read();

  /// Moves [query] to the front (deduped), capped at 5 entries.
  Future<void> record(String query);
}

/// SharedPreferences-backed [RecentSearchesStore]. Single key — the shell
/// is single-tenant, so no per-company namespacing is needed.
class SharedPrefsRecentSearchesStore implements RecentSearchesStore {
  const SharedPrefsRecentSearchesStore();

  static const _key = 'adawy_catalog.recent_searches';
  static const _maxEntries = 5;

  @override
  Future<List<String>> read() async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_key) ??
          const [];
    } catch (_) {
      // fail-closed: no prefs plugin (tests) — no recent searches
      return const [];
    }
  }

  @override
  Future<void> record(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      // newest first, first occurrence wins, capped at 5
      final seen = <String>{};
      final deduped = [
        q,
        ...prefs.getStringList(_key) ?? const <String>[],
      ].where(seen.add).toList();
      await prefs.setStringList(_key, deduped.take(_maxEntries).toList());
    } catch (_) {
      // fail-closed: nothing to persist into — session-only searches
    }
  }
}
