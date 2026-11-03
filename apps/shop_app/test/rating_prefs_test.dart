import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shop_app/features/rating/data/rating_prefs.dart';

/// TIPS-2  the rating prefs store: key/type identity contract (verbatim key
/// strings + native SharedPreferences types, shop_prefs_identity precedent)
/// and the epoch-ms round-trip (house rule: ints on disk,
/// DateTime.fromMillisecondsSinceEpoch on read). Mock-backed  zero platform
/// channels.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const store = RatingPrefs();

  test('fresh install: count 0 + default askable gate state', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await store.readSuccessCount(), 0);
    final state = await store.readGateState();
    expect(state.neverAsk, isFalse);
    expect(state.lastAskedAt, isNull);
  });

  test('success count round-trips as int under the pinned key', () async {
    SharedPreferences.setMockInitialValues({});
    await store.writeSuccessCount(4);
    expect(await store.readSuccessCount(), 4);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(RatingPrefs.kSuccessCountKey), isA<int>());
    expect(prefs.getInt(RatingPrefs.kSuccessCountKey), 4);
  });

  test('lastAskedAt round-trips as epoch-ms under the pinned key', () async {
    SharedPreferences.setMockInitialValues({});
    final askedAt = DateTime(2026, 10, 11, 12, 30);
    await store.writeLastAskedAt(askedAt);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(RatingPrefs.kLastAskedMsKey), isA<int>());
    expect(
      prefs.getInt(RatingPrefs.kLastAskedMsKey),
      askedAt.millisecondsSinceEpoch,
    );
    final state = await store.readGateState();
    expect(state.lastAskedAt, askedAt);
  });

  test('neverAsk round-trips as bool under the pinned key', () async {
    SharedPreferences.setMockInitialValues({});
    await store.writeNeverAsk();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(RatingPrefs.kNeverAskKey), isA<bool>());
    expect(prefs.getBool(RatingPrefs.kNeverAskKey), isTrue);
    expect((await store.readGateState()).neverAsk, isTrue);
  });
}
