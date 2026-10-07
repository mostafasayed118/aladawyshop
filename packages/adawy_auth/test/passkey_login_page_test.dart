import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// PASSKEY-AUTH (Task 4): login-page surface for the passkey entry —
/// rendered ONLY when the injected seam reports support, tap wires into
/// `AuthCubit.signInWithPasskey`. Mirrors `login_page_test.dart`'s surface
/// style with FAKE-backed storage/seam/backend (zero platform channels):
/// the frozen shop harness composes `AuthRepository` with NO seam, so its
/// old asserts stay intact — this file adds the supported=true world.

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
  _FakeBackend()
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
  Future<SupabasePasskeyOptions> passkeyAuthenticationOptions() async =>
      const SupabasePasskeyOptions(
        challengeId: 'challenge-1',
        options: {'rpId': 'adawygroup.com'},
      );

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

  _FakePasskeys({required this.supported});

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<PasskeyAssertionResult> authenticate(
    SupabasePasskeyOptions options,
  ) async => const PasskeyAssertionResult(credential: <String, Object?>{
    'id': 'cred-1',
    'rawId': 'cred-1',
    'type': 'public-key',
    'response': <String, Object?>{
      'clientDataJSON': 'cdj',
      'authenticatorData': 'ad',
      'signature': 'sig',
    },
  });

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

(AuthCubit, SecureStorageService) _cubit({required bool supported}) {
  final store = SecureStorageService(_Memory());
  final cubit = AuthCubit(
    AuthRepository(
      store,
      _testConfig,
      _FakeBio(),
      _FakeBackend(),
      _FakePasskeys(supported: supported),
    ),
    store,
  );
  return (cubit, store);
}

Future<void> _pump(WidgetTester t, AuthCubit cubit) => t.pumpWidget(
  MaterialApp(
    // context.str only reads the locale; MaterialApp's built-in
    // DefaultMaterialLocalizations suffice (no flutter_localizations dep
    // in adawy_auth — adding one is a PM-granted dep, not ours).
    home: BlocProvider.value(
      value: cubit,
      child: LoginPage(onOtpRequired: () {}),
    ),
  ),
);

void main() {
  testWidgets(
    'supported seam renders the passkey entry; tap runs the full sign-in '
    '(authenticated + otpVerified on disk)',
    (t) async {
      final (cubit, store) = _cubit(supported: true);
      await _pump(t, cubit);
      await t.pumpAndSettle(); // initState probe + one-shot entry animations

      expect(find.byIcon(Icons.fingerprint_rounded), findsOneWidget);

      await t.tap(find.byIcon(Icons.fingerprint_rounded));
      await t.pumpAndSettle();
      expect(cubit.state.status, AuthStatus.authenticated);
      expect(cubit.state.code, isNull);
      expect(await store.isSupabaseSession(), isTrue);
      expect(await store.isOtpVerified(), isTrue);
      await cubit.close();
    },
  );

  testWidgets('unsupported seam renders NO passkey entry', (t) async {
    final (cubit, _) = _cubit(supported: false);
    await _pump(t, cubit);
    await t.pumpAndSettle();

    expect(find.byIcon(Icons.fingerprint_rounded), findsNothing);
    await cubit.close();
  });
}
