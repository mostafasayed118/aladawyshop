import 'package:shared_preferences/shared_preferences.dart';

/// Key/value persistence port (CORE-BOOTSTRAP B1): the fail-closed shape the
/// shop stores (catalog_category_store.dart et al.) hand-rolled four times —
/// core owns the PATTERN, callers own their KEYS (never passed in here
/// implicitly, never namespaced by core).
///
/// `read()` returns null when nothing was saved OR when the prefs plugin is
/// unavailable; `write()` swallows plugin failures — a caller that cannot
/// persist degrades to session-only behavior instead of crashing. Both are
/// the deliberate fail-closed contract; callers needing louder errors should
/// wrap, not bend, this port.
abstract class PrefsStore<T> {
  /// The saved value, or null (nothing saved / no store).
  Future<T?> read();

  /// Persists [value].
  Future<void> write(T value);
}

/// SharedPreferences-backed [PrefsStore]. Static typed constructors pick
/// the native getter/setter pair (and pin `T`) — no stringly-typed
/// persistence, no JSON encoding surprises. Single-key by design (the shell
/// is single-tenant, so no per-company namespacing — same call shops make).
class SharedPrefsStore<T> implements PrefsStore<T> {
  const SharedPrefsStore._(this.key, this._access);

  /// String value under [key].
  static SharedPrefsStore<String> ofString(String key) =>
      SharedPrefsStore<String>._(key, const _StringAccess());

  /// Bool value under [key].
  static SharedPrefsStore<bool> ofBool(String key) =>
      SharedPrefsStore<bool>._(key, const _BoolAccess());

  /// Int value under [key].
  static SharedPrefsStore<int> ofInt(String key) =>
      SharedPrefsStore<int>._(key, const _IntAccess());

  /// Double value under [key].
  static SharedPrefsStore<double> ofDouble(String key) =>
      SharedPrefsStore<double>._(key, const _DoubleAccess());

  /// List-of-strings value under [key].
  static SharedPrefsStore<List<String>> ofStringList(String key) =>
      SharedPrefsStore<List<String>>._(key, const _StringListAccess());

  final String key;
  final _PrefsAccess<T> _access;

  @override
  Future<T?> read() async {
    try {
      return _access.read(await SharedPreferences.getInstance(), key);
    } catch (_) {
      // fail-closed: no prefs plugin (tests) — nothing saved
      return null;
    }
  }

  @override
  Future<void> write(T value) async {
    try {
      await _access.write(await SharedPreferences.getInstance(), key, value);
    } catch (_) {
      // fail-closed: nothing to persist into — session-only value
    }
  }
}

/// Type strategy: pairs a native getter with its native setter so
/// [SharedPrefsStore] stays const-constructible per type.
abstract class _PrefsAccess<T> {
  const _PrefsAccess();

  T? read(SharedPreferences prefs, String key);

  Future<void> write(SharedPreferences prefs, String key, T value);
}

class _StringAccess extends _PrefsAccess<String> {
  const _StringAccess();

  @override
  String? read(SharedPreferences prefs, String key) =>
      prefs.getString(key);

  @override
  Future<void> write(SharedPreferences prefs, String key, String value) =>
      prefs.setString(key, value);
}

class _BoolAccess extends _PrefsAccess<bool> {
  const _BoolAccess();

  @override
  bool? read(SharedPreferences prefs, String key) => prefs.getBool(key);

  @override
  Future<void> write(SharedPreferences prefs, String key, bool value) =>
      prefs.setBool(key, value);
}

class _IntAccess extends _PrefsAccess<int> {
  const _IntAccess();

  @override
  int? read(SharedPreferences prefs, String key) => prefs.getInt(key);

  @override
  Future<void> write(SharedPreferences prefs, String key, int value) =>
      prefs.setInt(key, value);
}

class _DoubleAccess extends _PrefsAccess<double> {
  const _DoubleAccess();

  @override
  double? read(SharedPreferences prefs, String key) => prefs.getDouble(key);

  @override
  Future<void> write(SharedPreferences prefs, String key, double value) =>
      prefs.setDouble(key, value);
}

class _StringListAccess extends _PrefsAccess<List<String>> {
  const _StringListAccess();

  @override
  List<String>? read(SharedPreferences prefs, String key) =>
      prefs.getStringList(key);

  @override
  Future<void> write(
    SharedPreferences prefs,
    String key,
    List<String> value,
  ) => prefs.setStringList(key, value);
}
