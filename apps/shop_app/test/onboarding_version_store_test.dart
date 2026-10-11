import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shop_app/shared/data/onboarding_version_store.dart';

/// ONBOARDING-S2c — shop's versioned seen-flag store: a fresh install reads
/// null (pending predicate true), writing kOnboardingVersion closes the gate
/// (predicate false). House mock: setMockInitialValues per test
/// (shop_prefs_identity_test.dart pattern).
void main() {
  test('fresh install: read() is null -> pending predicate is true', () async {
    SharedPreferences.setMockInitialValues({});
    const store = SharedPrefsOnboardingVersionStore();
    final seen = await store.read();
    expect(seen, isNull);
    expect((seen ?? 0) < kOnboardingVersion, isTrue);
  });

  test(
    'write(kOnboardingVersion): read() == 1 -> pending predicate is false',
    () async {
      SharedPreferences.setMockInitialValues({});
      const store = SharedPrefsOnboardingVersionStore();
      await store.write(kOnboardingVersion);
      expect(await store.read(), kOnboardingVersion);
      final seen = await store.read();
      expect((seen ?? 0) < kOnboardingVersion, isFalse);
    },
  );
}
