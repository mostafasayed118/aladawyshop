import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// Fail-closed demo gate (audit 2026-10-04): a stock build injects an EMPTY
/// AuthConfig. The demo match must never fire on empty-vs-empty —
/// login('', '') must land in the normal failure branches and
/// verifyOtp must never verify against an empty demoOtp.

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

/// Backend fake: always throws [loginError] from the password grant.
class _FakeBackend extends SupabaseAuthClient {
  final Object loginError;
  _FakeBackend(this.loginError)
    : super(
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
}

/// EMPTY config = what a stock build carries when the app injects nothing.
const emptyConfig = AuthConfig(demoEmail: '', demoPassword: '', demoOtp: '');

AuthRepository _repo({SupabaseAuthClient? backend}) => AuthRepository(
  SecureStorageService(_Memory()),
  emptyConfig,
  _Bio(),
  backend,
);

void main() {
  group('empty config — login fails closed', () {
    test("login('', '') → invalidCredentials, NOT otp_required", () async {
      final r = await _repo().login('', '');
      expect(r.isLeft(), isTrue);
      r.fold(
        (f) => expect(f.code, AuthErrorCode.invalidCredentials),
        (v) => fail('empty config must never return otp_required, got $v'),
      );
    });

    test('no input pair ever yields otp_required on an empty config', () async {
      const pairs = [
        ('', ''),
        ('someone@else.com', 'nope'),
        (' ', ' '),
        ('demo@adawygroup.com', 'whatever'),
      ];
      for (final (email, pass) in pairs) {
        final r = await _repo().login(email, pass);
        r.fold(
          (f) => expect(
            f.code,
            AuthErrorCode.invalidCredentials,
            reason: 'pair ($email, …)',
          ),
          (v) => fail('pair ($email, …) returned "$v" — demo gate leaked'),
        );
      }
    });

    test('backendTrouble semantics preserved: 503 → networkFallback', () async {
      final r = await _repo(
        backend: _FakeBackend(
          const SupabaseAuthException('server exploded', 503),
        ),
      ).login('someone@else.com', 'nope');
      expect(r.isLeft(), isTrue);
      r.fold(
        (f) => expect(f.code, AuthErrorCode.networkFallback),
        (_) => fail('expected Left'),
      );
    });
  });

  group('empty config — verifyOtp fails closed', () {
    test("verifyOtp('') → otpWrong failure", () async {
      final r = await _repo().verifyOtp('');
      expect(r.isLeft(), isTrue);
      r.fold(
        (f) => expect(f.code, AuthErrorCode.otpWrong),
        (_) => fail('empty demoOtp must never verify an empty code'),
      );
    });

    test('verifyOtp(anything) → failure on an empty config', () async {
      const codes = ['000000', '654321', '123456'];
      for (final code in codes) {
        final r = await _repo().verifyOtp(code);
        expect(r.isLeft(), isTrue, reason: 'code "$code" must not verify');
      }
    });
  });
}
