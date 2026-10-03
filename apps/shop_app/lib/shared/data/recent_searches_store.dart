import 'package:adawy_core/adawy_core.dart';

/// CATALOG-UX round 7 (2026-10-03): the last successful searches persist
/// per device — the worker re-searching the same weekly items taps a chip
/// instead of re-typing. Same fail-closed spirit as the tier store.
abstract class RecentSearchesStore {
  /// The saved searches, newest first (max [_maxEntries]).
  Future<List<String>> read();

  /// Moves [query] to the front (deduped), capped at 5 entries.
  Future<void> record(String query);
}

/// SHOP-PREFS: thin wrapper over core's [PrefsStore] (CORE-BOOTSTRAP B1) —
/// the stringList port carries the raw persistence; the cap/dedup behavior
/// stays here because it IS the contract (pinned by
/// `test/shop_prefs_identity_test.dart`).
class SharedPrefsRecentSearchesStore implements RecentSearchesStore {
  const SharedPrefsRecentSearchesStore();

  static const _key = 'adawy_catalog.recent_searches';
  static const _maxEntries = 5;
  static final _prefs = SharedPrefsStore.ofStringList(_key);

  @override
  Future<List<String>> read() async =>
      await _prefs.read() ?? const [];

  @override
  Future<void> record(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    // newest first, first occurrence wins, capped at 5
    final seen = <String>{};
    final deduped = [
      q,
      ...await _prefs.read() ?? const <String>[],
    ].where(seen.add).toList();
    await _prefs.write(deduped.take(_maxEntries).toList());
  }
}
