import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// PASSKEY-AUTH (Task 4): cubit coverage for the two passkey surfaces —
/// `checkPasskeySupport` (the login-page gate) and `signInWithPasskey`
/// (in-flight flags + the authenticated/error emissions). Follows the
/// `auth_cubit_test.dart` harness: in-memory storage fake, no platform
/// channels anywhere.
///
/// The backend/seam fakes mirror `passkey_repository_test.dart` (test files
/// are self-contained in this package — house style, no test-to-test imports).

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

class _FakeBio extends LocalAuthentication {
  @override
  Future<bool> get canCheckBiometrics async => false;
  @override
  Future<bool> isDeviceSupported() async => false;
  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<dynamic> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async => false;
}

const _testConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

class _FakeBackend extends SupabaseAuthClient {
  final Object? authenticationThrows;

  _FakeBackend({this.authenticationThrows})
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
  Future<SupabasePasskeyOptions> passkeyAuthenticationOptions() async {
    final error = authenticationThrows;
    if (error != null) throw error;
    return const SupabasePasskeyOptions(
      challengeId: 'challenge-1',
      options: {'rpId': 'aladawyshop.com'},
    );
  }

  @override
  Future<SupabaseSession> passkeyVerifyAuthentication({
    required String challengeId,
    required Map<String, Object?> credential,
  }) async => const SupabaseSession(
    accessToken: 'passkey-access',
    refreshToken: 'passkey-refresh',
    userId: 'user-1',
    email: 'passkey@adawy.test',
    expiresIn: 3600,
  );
}

class _FakePasskeys extends PasskeyAuthenticator {
  final bool supported;
  final Object? authenticateThrows;

  _FakePasskeys({this.supported = true, this.authenticateThrows});

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<PasskeyAssertionResult> authenticate(
    SupabasePasskeyOptions options,
  ) async {
    final error = authenticateThrows;
    if (error != null) throw error;
    return const PasskeyAssertionResult(credential: <String, Object?>{
      'id': 'cred-1',
      'rawId': 'cred-1',
      'type': 'public-key',
      'response': <String, Object?>{
        'clientDataJSON': 'cdj',
        'authenticatorData': 'ad',
        'signature': 'sig',
      },
    });
  }

  @override
  Future<PasskeyRegistrationResult> register(
    SupabasePasskeyOptions options,
  ) async => const PasskeyRegistrationResult(credential: <String, Object?>{
    'id': 'cred-1',
    'rawId': 'cred-1',
    'type': 'public-key',
    'response': <String, Object?>{'clientDataJSON': 'cdj', 'attestationObject': 'att'},
  });
}

(AuthCubit, SecureStorageService) _cubit({
  SupabaseAuthClient? backend,
  PasskeyAuthenticator? passkeys,
}) {
  final store = SecureStorageService(_Memory());
  final cubit = AuthCubit(
    AuthRepository(store, _testConfig, _FakeBio(), backend, passkeys),
    store,
  );
  return (cubit, store);
}

void main() {
  group('checkPasskeySupport', () {
    test('supported seam → passkeySupported true', () async {
      final (cubit, _) = _cubit(passkeys: _FakePasskeys(supported: true));
      await cubit.checkPasskeySupport();
      expect(cubit.state.passkeySupported, isTrue);
      await cubit.close();
    });

    test('unsupported seam → passkeySupported false', () async {
      final (cubit, _) = _cubit(passkeys: _FakePasskeys(supported: false));
      await cubit.checkPasskeySupport();
      expect(cubit.state.passkeySupported, isFalse);
      await cubit.close();
    });

    test('no seam (test/demo composition) → passkeySupported false', () async {
      final (cubit, _) = _cubit();
      await cubit.checkPasskeySupport();
      expect(cubit.state.passkeySupported, isFalse);
      await cubit.close();
    });
  });

  group('signInWithPasskey', () {
    test(
      'success: in-flight true → false, authenticated, code null, and the '
      'storage landed the full session + otpVerified',
      () async {
        final (cubit, store) = _cubit(
          backend: _FakeBackend(),
          passkeys: _FakePasskeys(supported: true),
        );
        final seen = <AuthState>[];
        final sub = cubit.stream.listen(seen.add);
        await cubit.signInWithPasskey();
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();

        expect(seen, isNotEmpty);
        expect(seen.first.passkeyInFlight, isTrue);
        expect(seen.last.status, AuthStatus.authenticated);
        expect(seen.last.code, isNull);
        expect(seen.last.message, isNull);
        expect(seen.last.passkeyInFlight, isFalse);
        // The bypass landed on disk (cubit → repository → storage chain).
        expect(await store.isSupabaseSession(), isTrue);
        expect(await store.isOtpVerified(), isTrue);
        await cubit.close();
      },
    );

    test(
      'backend failure → error status + passkeyFailed, in-flight released',
      () async {
        final (cubit, _) = _cubit(
          backend: _FakeBackend(
            authenticationThrows: const SupabaseAuthException(
              'auth.gotrue_passkey_passkey_disabled',
              400,
            ),
          ),
          passkeys: _FakePasskeys(),
        );
        final seen = <AuthState>[];
        final sub = cubit.stream.listen(seen.add);
        await cubit.signInWithPasskey();
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();

        expect(seen.first.passkeyInFlight, isTrue);
        expect(seen.last.status, AuthStatus.error);
        expect(seen.last.code, AuthErrorCode.passkeyFailed);
        expect(seen.last.passkeyInFlight, isFalse);
        await cubit.close();
      },
    );

    test(
      'cancelled ceremony → error status + passkeyCancelled, never a crash',
      () async {
        final (cubit, _) = _cubit(
          backend: _FakeBackend(),
          passkeys: _FakePasskeys(
            authenticateThrows: const PasskeyCeremonyCancelled(),
          ),
        );
        final seen = <AuthState>[];
        final sub = cubit.stream.listen(seen.add);
        await cubit.signInWithPasskey();
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();

        expect(seen.last.status, AuthStatus.error);
        expect(seen.last.code, AuthErrorCode.passkeyCancelled);
        expect(seen.last.passkeyInFlight, isFalse);
        await cubit.close();
      },
    );
  });
}
