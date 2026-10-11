import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/shared/routing/build_group_router.dart';

/// ONBOARDING-S2c — group's versioned seen-flag store (app-owned key over
/// core's SharedPrefsStore, defined in the router file): fresh install reads
/// null (pending predicate true), writing kOnboardingVersion closes the gate.
///
/// `shared_preferences` is not a declared dependency of this app (the store
/// reaches it through adawy_core), so the plugin is mocked at its method
/// channel instead of via SharedPreferences.setMockInitialValues: 'getAll'
/// serves the backing map (keys carry the 'flutter.' prefix the platform
/// strips) and setters return true — the legacy SharedPreferences instance
/// is a write-through cache, so a successful write is visible to read().
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/shared_preferences');
  final backing = <String, Object>{};

  setUp(() {
    backing.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getAll') {
            return Map<String, Object>.of(backing);
          }
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('fresh install: read() is null -> pending predicate is true', () async {
    final seen = await onboardingVersionStore.read();
    expect(seen, isNull);
    expect((seen ?? 0) < kOnboardingVersion, isTrue);
  });

  test(
    'write(kOnboardingVersion): read() == 1 -> pending predicate is false',
    () async {
      await onboardingVersionStore.write(kOnboardingVersion);
      expect(await onboardingVersionStore.read(), kOnboardingVersion);
      final seen = await onboardingVersionStore.read();
      expect((seen ?? 0) < kOnboardingVersion, isFalse);
    },
  );
}
