import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_helpers.dart';

/// E8 regression: [verifyPasswordResetCode] trims both args — a padded
/// email/code (paste with surrounding whitespace) reaches the backend
/// trimmed, exactly like step 1's email.
class _TrimProbeBackend extends SupabaseAuthClient {
  String? seenEmail;
  String? seenCode;

  _TrimProbeBackend(SecureStorageService probeStore)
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
  Future<SupabaseSession> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    seenEmail = email;
    seenCode = code;
    return const SupabaseSession(
      accessToken: 'reset-access',
      refreshToken: 'reset-refresh',
      userId: 'u1',
      email: 'mustafa@adawy.com',
      expiresIn: 3600,
    );
  }
}

void main() {
  test('E8: padded email/code are trimmed before the backend call', () async {
    final mem = TestMemoryStorage();
    final store = SecureStorageService(mem);
    final backend = _TrimProbeBackend(store);
    final repo = AuthRepository(store, testAuthConfig, FakeBioAuth(), backend);

    final r = await repo.verifyPasswordResetCode(
      '  mustafa@adawy.com\t',
      '  654321\n',
    );
    expect(r.isRight(), isTrue);
    expect(backend.seenEmail, 'mustafa@adawy.com');
    expect(backend.seenCode, '654321');
    // The verified code IS server auth — the session landed persisted.
    expect(await store.isSupabaseSession(), isTrue);
  });
}
