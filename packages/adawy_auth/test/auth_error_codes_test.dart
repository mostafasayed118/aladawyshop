import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// In-memory storage — SecureStorageService needs a platform channel.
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

class FakeBio extends LocalAuthentication {
  bool canCheck = true;
  bool supported = true;
  bool authResult = true;
  @override
  Future<bool> get canCheckBiometrics async => canCheck;
  @override
  Future<bool> isDeviceSupported() async => supported;
  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<dynamic> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async => authResult;
}

/// D5: the platform layer throws a raw device exception.
class ThrowingBio extends FakeBio {
  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<dynamic> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async => throw Exception('platform fingerprint HAL crashed: doom detail');
}

/// Backend fake: always throws [loginError] from the password grant.
/// TASK 34-S7 — exercises the D1/D2 code mapping without network.
class _FakeBackend extends SupabaseAuthClient {
  final Object loginError;
  final Object? signupError;
  _FakeBackend({
    this.loginError = const SupabaseAuthException(
      'Invalid login credentials',
      400,
    ),
    this.signupError,
  }) : super(
         dio: DioFactory.create(
           company: CompanyConfig('supplies'),
           secureStorage: SecureStorageService(_Memory()),
           enableLogging: false,
         ),
         supabaseUrl: 'https://fake.projects.supabase.co',
         anonKey: 'test-anon-key',
       );

  @override
  Future<SupabaseSession> signInWithPassword({
    required String email,
    required String password,
  }) async => throw loginError;

  @override
  Future<SupabaseSignUpResult> signUp({
    required String email,
    required String password,
    Map<String, Object?> userData = const {},
  }) async {
    final e = signupError;
    if (e != null) throw e;
    return const SupabaseSignUpResult(
      session: null,
      needsEmailConfirmation: true,
    );
  }
}

const testConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

const _secrets = ['test@adawy.test', 'Test#1234', 'Exception', 'doom'];

void _expectDiagnosticOnly(String message) {
  for (final s in _secrets) {
    expect(
      message,
      isNot(contains(s)),
      reason: 'failure text leaked "$s": $message',
    );
  }
}

AuthRepository _repo({_FakeBackend? backend, LocalAuthentication? bio}) {
  final store = SecureStorageService(_Memory());
  return AuthRepository(store, testConfig, bio ?? FakeBio(), backend);
}

void main() {
  group('D1 — backend credential rejection maps to a stable code', () {
    test('400 → invalidCredentials, backend text never surfaces', () async {
      final r = await _repo(
        backend: _FakeBackend(),
      ).login('test@adawy.test', 'Test#1234');
      expect(r.isLeft(), isTrue);
      r.fold((f) {
        expect(f.code, AuthErrorCode.invalidCredentials);
        _expectDiagnosticOnly(f.message);
      }, (_) => fail('expected Left'));
    });

    test('401 → invalidCredentials (no demo-gate fallthrough)', () async {
      final r = await _repo(
        backend: _FakeBackend(
          loginError: const SupabaseAuthException('bad creds', 401),
        ),
      ).login('test@adawy.test', 'Test#1234');
      r.fold(
        (f) => expect(f.code, AuthErrorCode.invalidCredentials),
        (_) => fail('expected Left'),
      );
    });
  });

  group('D2 — demo gate failure leaks no credentials', () {
    test(
      'mismatch → invalidCredentials, message carries no demo secrets',
      () async {
        final r = await _repo().login('someone@else.com', 'nope');
        expect(r.isLeft(), isTrue);
        r.fold((f) {
          expect(f.code, AuthErrorCode.invalidCredentials);
          _expectDiagnosticOnly(f.message);
        }, (_) => fail('expected Left'));
      },
    );

    test('demo gate still works offline (behaviour unchanged)', () async {
      final r = await _repo().login('test@adawy.test', 'Test#1234');
      expect(r.isRight(), isTrue);
      r.fold(
        (f) => fail('demo gate must accept its own credentials'),
        (v) => expect(v, 'otp_required'),
      );
    });
  });

  group('network fallback', () {
    test(
      'backend 503 + non-demo creds → networkFallback, raw text stripped',
      () async {
        final r = await _repo(
          backend: _FakeBackend(
            loginError: const SupabaseAuthException('server exploded', 503),
          ),
        ).login('someone@else.com', 'nope');
        expect(r.isLeft(), isTrue);
        r.fold((f) {
          expect(f.code, AuthErrorCode.networkFallback);
          expect(f.message, isNot(contains('server exploded')));
          _expectDiagnosticOnly(f.message);
        }, (_) => fail('expected Left'));
      },
    );
  });

  group('D3/D4 — pattern errors carry codes, no hardcoded Arabic', () {
    test('pattern < 4 → patternTooShort on the state', () async {
      final store = SecureStorageService(_Memory());
      final cubit = AuthCubit(_repo(), store);
      await cubit.login('test@adawy.test', 'Test#1234');
      await cubit.verifyOtp('654321');
      await cubit.savePattern([0, 1]);
      expect(cubit.state.status, AuthStatus.error);
      expect(cubit.state.code, AuthErrorCode.patternTooShort);
      expect(cubit.state.message, isNot(contains('ارسم')));
      await cubit.close();
    });

    test(
      'wrong pattern → patternWrong (then back to patternRequired)',
      () async {
        final mem = _Memory();
        final setup = AuthCubit(_repo(), SecureStorageService(mem));
        await setup.login('test@adawy.test', 'Test#1234');
        await setup.verifyOtp('654321');
        await setup.savePattern([0, 1, 4, 8]);
        await setup.close();

        final cubit = AuthCubit(_repo(), SecureStorageService(mem));
        final seen = <AuthErrorCode?>[];
        final sub = cubit.stream.listen((s) => seen.add(s.code));
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('654321');
        await cubit.verifyPattern([8, 4, 1, 0]);
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();
        expect(seen, contains(AuthErrorCode.patternWrong));
        expect(cubit.state.status, AuthStatus.patternRequired);
        expect(cubit.state.message, isNot(contains('النمط')));
        await cubit.close();
      },
    );
  });

  group('D5/D6 — biometric + OTP codes', () {
    Future<AuthCubit> atBiometric(LocalAuthentication bio) async {
      final store = SecureStorageService(_Memory());
      final cubit = AuthCubit(_repo(bio: bio), store);
      await cubit.login('test@adawy.test', 'Test#1234');
      await cubit.verifyOtp('654321');
      await cubit.savePattern([0, 1, 4, 8]);
      return cubit;
    }

    test(
      'device throws → biometricUnsupported, raw exception stripped',
      () async {
        final cubit = await atBiometric(ThrowingBio());
        await cubit.useBiometrics();
        expect(cubit.state.status, AuthStatus.error);
        expect(cubit.state.code, AuthErrorCode.biometricUnsupported);
        _expectDiagnosticOnly(cubit.state.message ?? '');
        await cubit.close();
      },
    );

    test('biometric rejected → biometricFailed', () async {
      final cubit = await atBiometric(FakeBio()..authResult = false);
      await cubit.useBiometrics();
      expect(cubit.state.code, AuthErrorCode.biometricFailed);
      _expectDiagnosticOnly(cubit.state.message ?? '');
      await cubit.close();
    });

    test('wrong OTP → otpWrong', () async {
      final store = SecureStorageService(_Memory());
      final cubit = AuthCubit(_repo(), store);
      await cubit.login('test@adawy.test', 'Test#1234');
      await cubit.verifyOtp('000000');
      expect(cubit.state.status, AuthStatus.error);
      expect(cubit.state.code, AuthErrorCode.otpWrong);
      await cubit.close();
    });
  });

  group('sign-up routing', () {
    test('no backend → signupUnavailable', () async {
      final r = await _repo().signUp(
        email: 'a@b.c',
        password: 'x',
        displayName: 'A',
      );
      r.fold(
        (f) => expect(f.code, AuthErrorCode.signupUnavailable),
        (_) => fail('expected Left'),
      );
    });

    test('backend throw → signupFailed, backend text stripped', () async {
      final r = await _repo(
        backend: _FakeBackend(
          signupError: const SupabaseAuthException(
            'User already registered',
            422,
          ),
        ),
      ).signUp(email: 'a@b.c', password: 'x', displayName: 'A');
      r.fold((f) {
        expect(f.code, AuthErrorCode.signupFailed);
        expect(f.message, isNot(contains('already registered')));
        _expectDiagnosticOnly(f.message);
      }, (_) => fail('expected Left'));
    });
  });

  group('cubit propagates the login code (wrong credentials)', () {
    test('state.code == invalidCredentials', () async {
      final store = SecureStorageService(_Memory());
      final cubit = AuthCubit(_repo(), store);
      await cubit.login('someone@else.com', 'nope');
      expect(cubit.state.status, AuthStatus.error);
      expect(cubit.state.code, AuthErrorCode.invalidCredentials);
      await cubit.close();
    });
  });

  group('AR/EN mapping covers every code', () {
    test('authError(code) is non-empty and locale-specific for all codes', () {
      const ar = AppStrings('ar');
      const en = AppStrings('en');
      for (final code in AuthErrorCode.values) {
        final arMsg = ar.authError(code);
        final enMsg = en.authError(code);
        expect(arMsg, isNotEmpty);
        expect(enMsg, isNotEmpty);
        expect(arMsg, isNot(enMsg), reason: 'code $code identical in AR/EN');
        _expectDiagnosticOnly(arMsg);
        _expectDiagnosticOnly(enMsg);
      }
    });
  });
}
