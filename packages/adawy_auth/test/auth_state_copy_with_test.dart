import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// Regression tests for the copyWith sentinel fix (audit#5 #1).
///
/// Before the fix, `AuthState.copyWith` assigned `message: message,
/// code: code` bare  every call omitting them silently wiped the S-7
/// error diagnostics. Contract now (house sentinel idiom, CartState):
/// omitted = PRESERVE, explicit null = CLEAR.

/// Thin aliases to the shared fakes (TEST-HYGIENE wave, zero logic change).
typedef _Memory = TestMemoryStorage;
typedef _Bio = FakeBioAuth;
const _config = testAuthConfig;

AuthRepository makeRepo() =>
    AuthRepository(SecureStorageService(_Memory()), _config, _Bio());

SecureStorageService makeStore() => SecureStorageService(_Memory());

/// A cubit whose user finished enrollment (pattern [0,1,4,8] stored).
Future<AuthCubit> enrolledCubit() async {
  final mem = _Memory();
  final setup = AuthCubit(
    AuthRepository(SecureStorageService(mem), _config, _Bio()),
    SecureStorageService(mem),
  );
  await setup.login('test@adawy.test', 'Test#1234');
  await setup.verifyOtp('654321');
  await setup.savePattern([0, 1, 4, 8]);
  await setup.close();
  final cubit = AuthCubit(
    AuthRepository(SecureStorageService(mem), _config, _Bio()),
    SecureStorageService(mem),
  );
  addTearDown(cubit.close);
  return cubit;
}

void main() {
  group('copyWith sentinel contract', () {
    const state = AuthState(
      status: AuthStatus.error,
      message: 'auth.pattern_wrong',
      code: AuthErrorCode.patternWrong,
    );

    test('omitted message/code PRESERVE the current values', () {
      final s = state.copyWith(status: AuthStatus.loading);
      expect(s.status, AuthStatus.loading);
      expect(s.message, 'auth.pattern_wrong');
      expect(s.code, AuthErrorCode.patternWrong);
    });

    test('fully-omitted copyWith is identity-preserving', () {
      final s = state.copyWith();
      expect(s, state);
    });

    test('explicit message: null clears message, PRESERVES code', () {
      final s = state.copyWith(message: null);
      expect(s.message, isNull);
      expect(s.code, AuthErrorCode.patternWrong);
    });

    test('explicit code: null clears code, PRESERVES message', () {
      final s = state.copyWith(code: null);
      expect(s.code, isNull);
      expect(s.message, 'auth.pattern_wrong');
    });

    test('setting a new message/code overwrites both', () {
      final s = state.copyWith(
        message: 'auth.otp_wrong',
        code: AuthErrorCode.otpWrong,
      );
      expect(s.message, 'auth.otp_wrong');
      expect(s.code, AuthErrorCode.otpWrong);
    });

    test('clearing both at once works (explicit success-clear idiom)', () {
      final cleared = state.copyWith(message: null, code: null);
      expect(cleared.status, AuthStatus.error);
      expect(cleared.message, isNull);
      expect(cleared.code, isNull);
    });
  });

  group('call-site intent  intended wipes are now explicit', () {
    test('login success → otpRequired clears a previous error', () async {
      final cubit = AuthCubit(makeRepo(), makeStore());
      addTearDown(cubit.close);
      await cubit.login('x', 'wrong'); // error: message+code set
      expect(cubit.state.code, AuthErrorCode.invalidCredentials);
      await cubit.login('test@adawy.test', 'Test#1234'); // success
      expect(cubit.state.status, AuthStatus.otpRequired);
      expect(cubit.state.message, isNull);
      expect(cubit.state.code, isNull);
      await cubit.close();
    });

    test('verifyOtp success → pattern states clear a previous error', () async {
      final cubit = AuthCubit(makeRepo(), makeStore());
      addTearDown(cubit.close);
      await cubit.login('test@adawy.test', 'Test#1234');
      await cubit.verifyOtp('000000'); // error
      expect(cubit.state.code, AuthErrorCode.otpWrong);
      await cubit.verifyOtp('654321'); // success, no pattern enrolled
      expect(cubit.state.status, AuthStatus.patternSetup);
      expect(cubit.state.message, isNull);
      expect(cubit.state.code, isNull);
      await cubit.close();
    });

    test('savePattern success clears the too-short error', () async {
      final cubit = AuthCubit(makeRepo(), makeStore());
      addTearDown(cubit.close);
      await cubit.login('test@adawy.test', 'Test#1234');
      await cubit.verifyOtp('654321');
      await cubit.savePattern([0, 1]); // too short → error
      expect(cubit.state.code, AuthErrorCode.patternTooShort);
      await cubit.savePattern([0, 1, 4, 8]); // success
      expect(cubit.state.status, AuthStatus.biometricRequired);
      expect(cubit.state.message, isNull);
      expect(cubit.state.code, isNull);
      await cubit.close();
    });

    test(
      'verifyPattern success clears a previous wrong-pattern error',
      () async {
        final cubit = await enrolledCubit();
        await cubit.verifyPattern([8, 4, 1, 0]); // wrong
        expect(cubit.state.status, AuthStatus.patternRequired);
        await cubit.verifyPattern([0, 1, 4, 8]); // correct
        expect(cubit.state.status, AuthStatus.biometricRequired);
        expect(cubit.state.message, isNull);
        expect(cubit.state.code, isNull);
        await cubit.close();
      },
    );

    test('skipBiometrics → authenticated clears diagnostics', () async {
      final cubit = await enrolledCubit();
      await cubit.verifyPattern([8, 4, 1, 0]); // error diagnostics set
      await cubit.skipBiometrics();
      expect(cubit.state.status, AuthStatus.authenticated);
      expect(cubit.state.message, isNull);
      expect(cubit.state.code, isNull);
      await cubit.close();
    });
  });

  group('call-site intent  incidental wipes are now PRESERVES', () {
    test(
      'verifyPattern re-arm (error → patternRequired) RETAINS code',
      () async {
        final cubit = await enrolledCubit();
        await cubit.verifyPattern([8, 4, 1, 0]);
        // The re-arm emit follows the error emit in the same call  the old
        // bare copyWith wiped the code as a side effect. Now preserved.
        expect(cubit.state.status, AuthStatus.patternRequired);
        expect(cubit.state.code, AuthErrorCode.patternWrong);
        expect(cubit.state.message, 'auth.pattern_wrong');
        await cubit.close();
      },
    );
  });
}
