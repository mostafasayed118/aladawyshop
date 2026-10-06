import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// Regression tests for the copyWith sentinel fix (audit#5 #1).
///
/// Before the fix, `AuthState.copyWith` assigned `message: message,
/// code: code` bare — every call omitting them silently wiped the S-7
/// error diagnostics. Contract now (house sentinel idiom, CartState):
/// omitted = PRESERVE, explicit null = CLEAR.

class _Memory extends FlutterSecureStorage {
  final map = <String, String>{};
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map[key];
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map.clear();
}

class _Bio extends LocalAuthentication {
  @override
  Future<bool> get canCheckBiometrics async => true;
  @override
  Future<bool> isDeviceSupported() async => true;
  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<dynamic> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async => true;
}

const _config = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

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
  return AuthCubit(
    AuthRepository(SecureStorageService(mem), _config, _Bio()),
    SecureStorageService(mem),
  );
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

  group('call-site intent — intended wipes are now explicit', () {
    test('login success → otpRequired clears a previous error', () async {
      final cubit = AuthCubit(makeRepo(), makeStore());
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
      cubit.skipBiometrics();
      expect(cubit.state.status, AuthStatus.authenticated);
      expect(cubit.state.message, isNull);
      expect(cubit.state.code, isNull);
      await cubit.close();
    });
  });

  group('call-site intent — incidental wipes are now PRESERVES', () {
    test(
      'verifyPattern re-arm (error → patternRequired) RETAINS code',
      () async {
        final cubit = await enrolledCubit();
        await cubit.verifyPattern([8, 4, 1, 0]);
        // The re-arm emit follows the error emit in the same call — the old
        // bare copyWith wiped the code as a side effect. Now preserved.
        expect(cubit.state.status, AuthStatus.patternRequired);
        expect(cubit.state.code, AuthErrorCode.patternWrong);
        expect(cubit.state.message, 'auth.pattern_wrong');
        await cubit.close();
      },
    );
  });
}
