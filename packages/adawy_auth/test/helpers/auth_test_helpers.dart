import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// Shared auth test fakes (TEST-HYGIENE wave, owner-approved waiver to the
/// no-test-to-test-imports rule, this wave only).
///
/// Verbatim-moved from auth_cubit_test.dart / passkey_cubit_test.dart /
/// auth_state_copy_with_test.dart: in-memory storage, configurable biometric
/// fake (defaults match the auth_cubit FakeBio), shared AuthConfig fixture.
/// Per-file thin aliases preserve existing private names, zero logic change.
class TestMemoryStorage extends FlutterSecureStorage {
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

class FakeBioAuth extends LocalAuthentication {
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

const testAuthConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

AuthCubit makeTestAuthCubit({FakeBioAuth? bio, TestMemoryStorage? mem}) {
  final m = mem ?? TestMemoryStorage();
  final store = SecureStorageService(m);
  return AuthCubit(
    AuthRepository(store, testAuthConfig, bio ?? FakeBioAuth()),
    store,
  );
}

Future<List<AuthStatus>> runTestAuthFlow(
  AuthCubit cubit,
  Future<void> Function() steps,
) async {
  final seen = <AuthStatus>[];
  final sub = cubit.stream.listen((s) => seen.add(s.status));
  addTearDown(sub.cancel);
  await steps();
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return seen;
}
