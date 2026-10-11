import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// E4 regression: a stale held session must not survive a direct persist.
///
/// Scenario: an older password grant is still inside the local gate (its
/// session is HELD in memory) when a fresh grant persists directly
/// ([signUp] with auto-confirm). A late gate completion
/// ([commitPendingSession]) must then be a no-op — the fresh session on
/// disk must survive, never be clobbered by the stale one.
class _StaleGateBackend extends SupabaseAuthClient {
  _StaleGateBackend(SecureStorageService probeStore)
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
    accessToken: 'old-gate-access',
    refreshToken: 'old-gate-refresh',
    userId: 'user-old',
    email: 'old@adawy.test',
    expiresIn: 3600,
  );

  @override
  Future<SupabaseSignUpResult> signUp({
    required String email,
    required String password,
    Map<String, Object?>? userData,
  }) async => const SupabaseSignUpResult(
    session: SupabaseSession(
      accessToken: 'fresh-signup-access',
      refreshToken: 'fresh-signup-refresh',
      userId: 'user-new',
      email: 'new@adawy.test',
      expiresIn: 3600,
    ),
    needsEmailConfirmation: false,
  );
}

void main() {
  test('E4: late gate completion cannot clobber the fresh session', () async {
    final mem = TestMemoryStorage();
    final store = SecureStorageService(mem);
    final repo = AuthRepository(
      store,
      testAuthConfig,
      FakeBioAuth(),
      _StaleGateBackend(store),
    );

    // Older password grant: held in memory, nothing on disk yet.
    final loginResult = await repo.login('old@adawy.test', 'Old#1234');
    expect(loginResult.isRight(), isTrue);
    expect(await store.isSupabaseSession(), isFalse);

    // Fresh grant persists directly (auto-confirm sign-up).
    final signUpResult = await repo.signUp(
      email: 'new@adawy.test',
      password: 'New#1234',
      displayName: 'New',
    );
    expect(signUpResult.isRight(), isTrue);
    expect(await store.token(), 'fresh-signup-access');

    // The late gate completion must be a no-op now.
    await repo.commitPendingSession();
    expect(await store.token(), 'fresh-signup-access');
    expect(await store.refreshToken(), 'fresh-signup-refresh');
  });
}
