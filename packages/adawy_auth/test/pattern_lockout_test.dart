import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// E5 regression: pattern verify mirrors the OTP attempt guard — after 5
/// consecutive wrong patterns the layer locks for 5 minutes: even the
/// CORRECT pattern is rejected until the cooldown elapses.
void main() {
  Future<AuthCubit> enrolledCubit(TestMemoryStorage mem) async {
    final store = SecureStorageService(mem);
    final cubit = AuthCubit(AuthRepository(store, testAuthConfig), store);
    addTearDown(cubit.close);
    await cubit.savePattern([0, 1, 4, 8]);
    expect(cubit.state.status, AuthStatus.biometricRequired);
    return cubit;
  }

  test(
    'E5: lockout after 5 wrong patterns; correct rejected while locked',
    () async {
      final mem = TestMemoryStorage();
      final cubit = await enrolledCubit(mem);
      final store = SecureStorageService(mem);

      for (var i = 0; i < 5; i++) {
        final seen = <AuthStatus>[];
        final sub = cubit.stream.listen((s) => seen.add(s.status));
        await cubit.verifyPattern([8, 4, 1, 0]);
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();
        expect(seen, [AuthStatus.error, AuthStatus.patternRequired]);
      }
      expect(await store.patternLockedUntil(), isNotNull);

      // Locked: the CORRECT pattern is still rejected.
      final seen = <AuthStatus>[];
      final sub = cubit.stream.listen((s) => seen.add(s.status));
      await cubit.verifyPattern([0, 1, 4, 8]);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(seen, [AuthStatus.error, AuthStatus.patternRequired]);
      expect(cubit.state.code, AuthErrorCode.patternWrong);
      await cubit.close();
    },
  );

  test('E5: an elapsed cooldown resets the guard (correct accepted)', () async {
    final mem = TestMemoryStorage();
    final cubit = await enrolledCubit(mem);
    final store = SecureStorageService(mem);

    for (var i = 0; i < 5; i++) {
      await cubit.verifyPattern([8, 4, 1, 0]);
    }
    expect(await store.patternLockedUntil(), isNotNull);

    // Simulate the cooldown elapsing.
    await store.setPatternLockedUntil(
      DateTime.now().subtract(const Duration(seconds: 1)),
    );
    await cubit.verifyPattern([0, 1, 4, 8]);
    expect(cubit.state.status, AuthStatus.biometricRequired);
    expect(await store.patternLockedUntil(), isNull);
    await cubit.close();
  });

  test('E5: a success resets the consecutive-failure counter', () async {
    final mem = TestMemoryStorage();
    final cubit = await enrolledCubit(mem);
    final store = SecureStorageService(mem);

    await cubit.verifyPattern([8, 4, 1, 0]);
    await cubit.verifyPattern([8, 4, 1, 0]);
    await cubit.verifyPattern([0, 1, 4, 8]);
    expect(cubit.state.status, AuthStatus.biometricRequired);
    expect(await store.patternLockedUntil(), isNull);
    await cubit.close();
  });
}
