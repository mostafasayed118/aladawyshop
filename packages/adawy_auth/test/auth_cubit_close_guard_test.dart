import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// E9 regression: the passkey methods must never emit after the cubit
/// closed (house F2 guard from PasskeysCubit). A close mid-ceremony is a
/// silent no-op — awaiting the in-flight call completes normally instead
/// of throwing StateError.
///
/// Fakes mirror passkey_cubit_test.dart (test files are self-contained in
/// this package — house style, no test-to-test imports).
class _GatedBackend extends SupabaseAuthClient {
  final Completer<SupabaseSession> verifyGate = Completer();

  _GatedBackend(SecureStorageService probeStore)
    : super(
        dio: DioFactory.create(
          company: CompanyConfig('supplies'),
          secureStorage: probeStore,
          enableLogging: false,
        ),
        supabaseUrl: 'https://fake.projects.supabase.co',
        anonKey: 'test-anon-key',
      );

  @override
  Future<SupabasePasskeyOptions> passkeyAuthenticationOptions() async =>
      const SupabasePasskeyOptions(
        challengeId: 'challenge-1',
        options: {'rpId': 'aladawyshop.com'},
      );

  @override
  Future<SupabaseSession> passkeyVerifyAuthentication({
    required String challengeId,
    required Map<String, Object?> credential,
  }) => verifyGate.future;
}

class _GatedPasskeys extends PasskeyAuthenticator {
  final Completer<bool> supportGate = Completer();

  @override
  Future<bool> isSupported() => supportGate.future;

  @override
  Future<PasskeyAssertionResult> authenticate(
    SupabasePasskeyOptions options,
  ) async => const PasskeyAssertionResult(
    credential: <String, Object?>{
      'id': 'cred-1',
      'rawId': 'cred-1',
      'type': 'public-key',
      'response': <String, Object?>{
        'clientDataJSON': 'cdj',
        'authenticatorData': 'ad',
        'signature': 'sig',
      },
    },
  );

  @override
  Future<PasskeyRegistrationResult> register(
    SupabasePasskeyOptions options,
  ) async => const PasskeyRegistrationResult(
    credential: <String, Object?>{
      'id': 'cred-1',
      'rawId': 'cred-1',
      'type': 'public-key',
      'response': <String, Object?>{'clientDataJSON': 'cdj'},
    },
  );
}

(AuthCubit, _GatedBackend, _GatedPasskeys) makeGatedCubit() {
  final mem = TestMemoryStorage();
  final store = SecureStorageService(mem);
  final backend = _GatedBackend(store);
  final passkeys = _GatedPasskeys();
  final cubit = AuthCubit(
    AuthRepository(store, testAuthConfig, FakeBioAuth(), backend, passkeys),
    store,
  );
  return (cubit, backend, passkeys);
}

void main() {
  test(
    'E9: signInWithPasskey closed mid-ceremony completes silently',
    () async {
      final (cubit, backend, _) = makeGatedCubit();
      var emittedAfterClose = 0;
      final sub = cubit.stream.listen((_) => emittedAfterClose++);

      final flight = cubit.signInWithPasskey();
      // Let the ceremony reach the gated verify.
      await Future<void>.delayed(Duration.zero);
      await cubit.close();
      final terminalCount = emittedAfterClose;
      backend.verifyGate.complete(
        const SupabaseSession(
          accessToken: 'late-access',
          refreshToken: 'late-refresh',
          userId: 'user-1',
          email: 'passkey@adawy.test',
          expiresIn: 3600,
        ),
      );
      // Must complete normally (pre-fix: StateError from emit-after-close).
      await flight;
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(emittedAfterClose, terminalCount);
    },
  );

  test('E9: checkPasskeySupport closed mid-probe completes silently', () async {
    final (cubit, _, passkeys) = makeGatedCubit();

    final flight = cubit.checkPasskeySupport();
    await Future<void>.delayed(Duration.zero);
    await cubit.close();
    passkeys.supportGate.complete(true);
    await flight;
    expect(cubit.state.passkeySupported, isFalse);
  });
}
