import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// G3 coverage, CTA half: the biometric CTA commits the held gate session
/// BEFORE emitting authenticated, so the token is on disk before the
/// UI/sync layer moves.
///
/// (The skip half is UNCOVERABLE here: E11 is BLOCKED-frozen-test — the
/// frozen sync-emit test pins skipBiometrics synchronous, so no new test
/// may await it. See the wave report.)
class _GateBackend extends SupabaseAuthClient {
  _GateBackend(SecureStorageService probeStore)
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
  Future<SupabaseSession> signInWithPassword({
    required String email,
    required String password,
  }) async => const SupabaseSession(
    accessToken: 'gate-access-token',
    refreshToken: 'gate-refresh-token',
    userId: 'user-1',
    email: 'gate@adawy.test',
    expiresIn: 3600,
  );
}

void main() {
  test(
    'G3: biometric CTA success persists the held session, then auth',
    () async {
      final mem = TestMemoryStorage();
      final store = SecureStorageService(mem);
      final cubit = AuthCubit(
        AuthRepository(
          store,
          testAuthConfig,
          FakeBioAuth(),
          _GateBackend(store),
        ),
        store,
      );
      addTearDown(cubit.close);

      // Drive the gate to the biometric layer: real password grant (held in
      // memory) → demo OTP → fresh pattern enrollment.
      await cubit.login('gate@adawy.test', 'Gate#1234');
      expect(cubit.state.status, AuthStatus.otpRequired);
      await cubit.verifyOtp('654321');
      await cubit.savePattern([0, 1, 4, 8]);
      expect(cubit.state.status, AuthStatus.biometricRequired);
      expect(await store.isSupabaseSession(), isFalse);

      await cubit.useBiometrics();
      expect(cubit.state.status, AuthStatus.authenticated);
      expect(cubit.state.code, isNull);
      expect(await store.token(), 'gate-access-token');
      expect(await store.isBioEnabled(), isTrue);
      await cubit.close();
    },
  );
}
