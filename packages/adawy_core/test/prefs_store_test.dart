import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// CORE-BOOTSTRAP B1: SharedPrefsStore mirrors the 4 shop stores' fail-closed
/// shape — core owns the pattern, CALLERS own the keys.
///
/// ORDER MATTERS: the fail-closed tests must run BEFORE any
/// `setMockInitialValues` call — the mock swaps the global platform instance
/// for the rest of the process, and this suite does not un-swap it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('fail-closed read: no prefs plugin -> null, never throws', () async {
    // No setMockInitialValues -> the channel is unmocked and the underlying
    // platform call fails — exactly the shop stores' "no prefs plugin"
    // scenario. The store must degrade to session-only, not crash.
    final store = SharedPrefsStore.ofString('adawy_test.failclosed');
    expect(await store.read(), isNull);
  });

  test('fail-closed write: plugin error -> swallowed, never throws', () async {
    final store = SharedPrefsStore.ofString('adawy_test.failclosed');
    await expectLater(store.write('v'), completes);
    expect(await store.read(), isNull);
  });

  test('string round-trip: write then read returns the value', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPrefsStore.ofString('adawy_test.string');
    await store.write('hello');
    expect(await store.read(), 'hello');
  });

  test('bool/int/double/stringList round-trips', () async {
    SharedPreferences.setMockInitialValues({});
    const key = 'adawy_test.typed';
    final boolStore = SharedPrefsStore.ofBool(key);
    await boolStore.write(true);
    expect(await boolStore.read(), isTrue);

    final intStore = SharedPrefsStore.ofInt('$key.int');
    await intStore.write(42);
    expect(await intStore.read(), 42);

    final doubleStore = SharedPrefsStore.ofDouble('$key.double');
    await doubleStore.write(1.5);
    expect(await doubleStore.read(), 1.5);

    final listStore = SharedPrefsStore.ofStringList('$key.list');
    await listStore.write(['a', 'b']);
    expect(await listStore.read(), ['a', 'b']);
  });

  test('unset key reads null (nothing saved)', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPrefsStore.ofString('adawy_test.unset');
    expect(await store.read(), isNull);
  });

  test('keys are caller-owned: two keys never collide', () async {
    SharedPreferences.setMockInitialValues({});
    final a = SharedPrefsStore.ofString('adawy_test.a');
    final b = SharedPrefsStore.ofString('adawy_test.b');
    await a.write('from-a');
    await b.write('from-b');
    expect(await a.read(), 'from-a');
    expect(await b.read(), 'from-b');
  });
}
