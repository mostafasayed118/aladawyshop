import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// G3 coverage (biometric CTA / skip): both terminal paths commit the held
/// gate session BEFORE emitting authenticated, so the token is on disk
/// before the UI/sync layer moves.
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

Future<(AuthCubit, SecureStorageService)> gatedCubit() async {
  final mem = TestMemoryStorage();
  final store = SecureStorageService(mem);
  final cubit = AuthCubit(
    AuthRepository(store, testAuthConfig, FakeBioAuth(), _GateBackend(store)),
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
  // The real session is still HELD, nothing persisted yet.
  expect(await store.isSupabaseSession(), isFalse);
  return (cubit, store);
}

void main() {
  test('G3: skip persists the held session then emits authenticated', () async {
    final (cubit, store) = await gatedCubit();
    await cubit.skipBiometrics();
    expect(cubit.state.status, AuthStatus.authenticated);
    expect(cubit.state.code, isNull);
    expect(await store.token(), 'gate-access-token');
    expect(await store.refreshToken(), 'gate-refresh-token');
    await cubit.close();
  });

  test('G3: biometric CTA success persists the held session, then auth', () async {
    final (cubit, store) = await gatedCubit();
    await cubit.useBiometrics();
    expect(cubit.state.status, AuthStatus.authenticated);
    expect(cubit.state.code, isNull);
    expect(await store.token(), 'gate-access-token');
    expect(await store.isBioEnabled(), isTrue);
    await cubit.close();
  });
}
