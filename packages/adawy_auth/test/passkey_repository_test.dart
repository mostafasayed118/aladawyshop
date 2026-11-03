import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// PASSKEY-AUTH (Task 4): repository coverage for the two passkey flows —
/// orchestration order, the ratified gate bypass (`saveSupabaseSession` +
/// `setOtpVerified(true)`), and the seam/backend → stable-code mapping.
/// Zero platform channels: the ceremony is a fake [PasskeyAuthenticator]
/// seam, the backend a fake [SupabaseAuthClient] subclass (house pattern,
/// `auth_error_codes_test.dart`), storage an in-memory fake (mirrors
/// `auth_cubit_test.dart`).

/// In-memory storage  SecureStorageService needs a platform channel.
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

/// Fake GoTrue backend: overrides ONLY the passkey methods (the real Dio
/// never fires). Records every passkey call into a shared [calls] list so
/// tests assert the options → ceremony → verify orchestration order across
/// BOTH fakes.
class _FakeBackend extends SupabaseAuthClient {
  final List<String> calls;
  final Object? authenticationThrows;
  String? verifyChallengeId;
  Map<String, Object?>? verifyCredential;
  String? registrationAccessToken;
  String? verifyRegistrationChallengeId;
  Map<String, Object?>? verifyRegistrationCredential;

  _FakeBackend(this.calls, {this.authenticationThrows})
    : super(
        dio: DioFactory.create(
          company: CompanyConfig('supplies'),
          secureStorage: SecureStorageService(_Memory()),
          enableLogging: false,
        ),
        supabaseUrl: 'https://fake.projects.supabase.co',
        anonKey: 'test-anon-key',
      );

  static const _authOptions = SupabasePasskeyOptions(
    challengeId: 'auth-challenge',
    options: {'rpId': 'aladawyshop.com'},
  );
  static const _regOptions = SupabasePasskeyOptions(
    challengeId: 'reg-challenge',
    options: {'rpId': 'aladawyshop.com'},
  );
  static const _session = SupabaseSession(
    accessToken: 'passkey-access',
    refreshToken: 'passkey-refresh',
    userId: 'user-1',
    email: 'passkey@adawy.test',
    expiresIn: 3600,
  );

  @override
  Future<SupabasePasskeyOptions> passkeyAuthenticationOptions() async {
    calls.add('authenticationOptions');
    final error = authenticationThrows;
    if (error != null) throw error;
    return _authOptions;
  }

  @override
  Future<SupabaseSession> passkeyVerifyAuthentication({
    required String challengeId,
    required Map<String, Object?> credential,
  }) async {
    calls.add('verifyAuthentication');
    verifyChallengeId = challengeId;
    verifyCredential = credential;
    return _session;
  }

  @override
  Future<SupabasePasskeyOptions> passkeyRegistrationOptions({
    required String accessToken,
  }) async {
    calls.add('registrationOptions');
    registrationAccessToken = accessToken;
    return _regOptions;
  }

  @override
  Future<void> passkeyVerifyRegistration({
    required String accessToken,
    required String challengeId,
    required Map<String, Object?> credential,
  }) async {
    calls.add('verifyRegistration');
    verifyRegistrationChallengeId = challengeId;
    verifyRegistrationCredential = credential;
  }
}

/// Fake ceremony seam  throws on demand, records the options it received.
class _FakePasskeys extends PasskeyAuthenticator {
  final List<String> calls;
  final Object? authenticateThrows;
  SupabasePasskeyOptions? lastOptions;

  _FakePasskeys(this.calls, {this.authenticateThrows});

  static const _assertionCredential = <String, Object?>{
    'id': 'assertion-cred',
    'rawId': 'assertion-cred',
    'type': 'public-key',
    'response': <String, Object?>{
      'clientDataJSON': 'cdj',
      'authenticatorData': 'ad',
      'signature': 'sig',
    },
  };
  static const _registrationCredential = <String, Object?>{
    'id': 'attestation-cred',
    'rawId': 'attestation-cred',
    'type': 'public-key',
    'response': <String, Object?>{
      'clientDataJSON': 'cdj',
      'attestationObject': 'att',
    },
  };

  @override
  Future<bool> isSupported() async => true;

  @override
  Future<PasskeyAssertionResult> authenticate(
    SupabasePasskeyOptions options,
  ) async {
    calls.add('authenticate');
    lastOptions = options;
    final error = authenticateThrows;
    if (error != null) throw error;
    return const PasskeyAssertionResult(credential: _assertionCredential);
  }

  @override
  Future<PasskeyRegistrationResult> register(
    SupabasePasskeyOptions options,
  ) async {
    calls.add('register');
    lastOptions = options;
    return const PasskeyRegistrationResult(credential: _registrationCredential);
  }
}

AuthRepository _repo(
  SecureStorageService store, {
  SupabaseAuthClient? backend,
  PasskeyAuthenticator? passkeys,
}) => AuthRepository(store, _testConfig, _FakeBio(), backend, passkeys);

AuthFailure _leftOf(Either<AuthFailure, Object?> r) =>
    r.fold((f) => f, (Object? _) => fail('expected Left'));

void main() {
  group('signInWithPasskey  fail-closed compositions', () {
    test('auth == null (demo build) → Left passkey_unavailable', () async {
      final store = SecureStorageService(_Memory());
      final r = await _repo(store).signInWithPasskey();
      final f = _leftOf(r);
      expect(f.code, AuthErrorCode.passkeyFailed);
      expect(f.message, 'auth.passkey_unavailable');
    });

    test('passkeys == null (seam absent) → Left passkey_unavailable', () async {
      final store = SecureStorageService(_Memory());
      final backend = _FakeBackend([]);
      final r = await _repo(store, backend: backend).signInWithPasskey();
      final f = _leftOf(r);
      expect(f.code, AuthErrorCode.passkeyFailed);
      expect(f.message, 'auth.passkey_unavailable');
      // Failed closed BEFORE touching the backend.
      expect(backend.calls, isEmpty);
    });
  });

  group('signInWithPasskey  success (the ratified gate bypass)', () {
    test(
      'options → authenticate → verify in order; session persisted DIRECTLY '
      '(saveSupabaseSession) and setOtpVerified(true)  no pending gate',
      () async {
        final mem = _Memory();
        final store = SecureStorageService(mem);
        final calls = <String>[];
        final backend = _FakeBackend(calls);
        final seam = _FakePasskeys(calls);
        final r = await _repo(
          store,
          backend: backend,
          passkeys: seam,
        ).signInWithPasskey();

        final session = r.fold(
          (f) => fail('expected Right: ${f.code}'),
          (s) => s,
        );
        expect(session.accessToken, 'passkey-access');
        expect(session.refreshToken, 'passkey-refresh');
        // Orchestration order across BOTH fakes, shared list.
        expect(calls, [
          'authenticationOptions',
          'authenticate',
          'verifyAuthentication',
        ]);
        // The ceremony ran on the options the backend issued; the verify
        // echoed the challengeId back with the seam's credential.
        expect(seam.lastOptions!.challengeId, 'auth-challenge');
        expect(backend.verifyChallengeId, 'auth-challenge');
        expect(backend.verifyCredential, _FakePasskeys._assertionCredential);
        // THE critical behavior: full session on disk + OTP gate pre-verified
        // (passkey grant lands DIRECTLY  P3 pending semantics apply to the
        // password grant only, owner-ratified 2026-10-07).
        expect(await store.isSupabaseSession(), isTrue);
        expect(await store.token(), 'passkey-access');
        expect(await store.refreshToken(), 'passkey-refresh');
        expect(await store.isOtpVerified(), isTrue);
      },
    );
  });

  group('signInWithPasskey  error mapping (stable codes only)', () {
    test('PasskeyCeremonyCancelled → passkeyCancelled', () async {
      final store = SecureStorageService(_Memory());
      final calls = <String>[];
      final seam = _FakePasskeys(
        calls,
        authenticateThrows: const PasskeyCeremonyCancelled(),
      );
      final f = _leftOf(
        await _repo(
          store,
          backend: _FakeBackend(calls),
          passkeys: seam,
        ).signInWithPasskey(),
      );
      expect(f.code, AuthErrorCode.passkeyCancelled);
      expect(f.message, 'auth.passkey_cancelled');
    });

    test('PasskeyUnavailable → passkeyUnsupported', () async {
      final store = SecureStorageService(_Memory());
      final calls = <String>[];
      final seam = _FakePasskeys(
        calls,
        authenticateThrows: const PasskeyUnavailable(),
      );
      final f = _leftOf(
        await _repo(
          store,
          backend: _FakeBackend(calls),
          passkeys: seam,
        ).signInWithPasskey(),
      );
      expect(f.code, AuthErrorCode.passkeyUnsupported);
      expect(f.message, 'auth.passkey_unsupported');
    });

    test('PasskeyCeremonyFailure → passkeyFailed', () async {
      final store = SecureStorageService(_Memory());
      final calls = <String>[];
      final seam = _FakePasskeys(
        calls,
        authenticateThrows: const PasskeyCeremonyFailure(),
      );
      final f = _leftOf(
        await _repo(
          store,
          backend: _FakeBackend(calls),
          passkeys: seam,
        ).signInWithPasskey(),
      );
      expect(f.code, AuthErrorCode.passkeyFailed);
      expect(f.message, 'auth.passkey_failed');
    });

    test(
      'SupabaseAuthException → passkeyFailed, NO backend text echo',
      () async {
        final store = SecureStorageService(_Memory());
        final calls = <String>[];
        final backend = _FakeBackend(
          calls,
          authenticationThrows: const SupabaseAuthException(
            'auth.gotrue_passkey_passkey_disabled',
            400,
          ),
        );
        final f = _leftOf(
          await _repo(
            store,
            backend: backend,
            passkeys: _FakePasskeys(calls),
          ).signInWithPasskey(),
        );
        expect(f.code, AuthErrorCode.passkeyFailed);
        expect(f.message, 'auth.passkey_failed');
        expect(f.message, isNot(contains('passkey_disabled')));
      },
    );
  });

  group('registerPasskey', () {
    test('no persisted session (store.token() null) → Left passkey_no_session, '
        'backend never called', () async {
      final store = SecureStorageService(_Memory());
      final calls = <String>[];
      final backend = _FakeBackend(calls);
      final f = _leftOf(
        await _repo(
          store,
          backend: backend,
          passkeys: _FakePasskeys(calls),
        ).registerPasskey(),
      );
      expect(f.code, AuthErrorCode.passkeyFailed);
      expect(f.message, 'auth.passkey_no_session');
      expect(backend.calls, isEmpty);
    });

    test('success: registrationOptions → register → verifyRegistration, '
        'verify carries the options challengeId + the seam credential + the '
        'persisted access token', () async {
      final mem = _Memory();
      final store = SecureStorageService(mem);
      await store.saveSupabaseSession(
        accessToken: 'reg-access',
        refreshToken: 'reg-refresh',
      );
      final calls = <String>[];
      final backend = _FakeBackend(calls);
      final seam = _FakePasskeys(calls);
      final r = await _repo(
        store,
        backend: backend,
        passkeys: seam,
      ).registerPasskey();
      expect(r.isRight(), isTrue);
      expect(calls, ['registrationOptions', 'register', 'verifyRegistration']);
      expect(seam.lastOptions!.challengeId, 'reg-challenge');
      expect(backend.registrationAccessToken, 'reg-access');
      expect(backend.verifyRegistrationChallengeId, 'reg-challenge');
      expect(
        backend.verifyRegistrationCredential,
        _FakePasskeys._registrationCredential,
      );
    });
  });
}
