import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// In-memory storage — SecureStorageService needs a platform channel.
class MemorySecureStorage extends FlutterSecureStorage {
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

class FakeBio extends LocalAuthentication {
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

const testConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

AuthCubit makeCubit({FakeBio? bio, MemorySecureStorage? mem}) {
  final m = mem ?? MemorySecureStorage();
  final store = SecureStorageService(m);
  return AuthCubit(AuthRepository(store, testConfig, bio ?? FakeBio()), store);
}

Future<List<AuthStatus>> runFlow(
  AuthCubit cubit,
  Future<void> Function() steps,
) async {
  final seen = <AuthStatus>[];
  final sub = cubit.stream.listen((s) => seen.add(s.status));
  await steps();
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return seen;
}

void main() {
  group('layer order — first run (no pattern)', () {
    test('login → otp → patternSetup → biometric → authenticated', () async {
      final cubit = makeCubit();
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('654321');
        await cubit.savePattern([0, 1, 4, 8]);
        await cubit.useBiometrics();
      });
      expect(seen, [
        AuthStatus.loading, // login
        AuthStatus.otpRequired,
        AuthStatus.loading, // verifyOtp
        AuthStatus.patternSetup,
        AuthStatus.biometricRequired,
        AuthStatus.authenticated,
      ]);
      await cubit.close();
    });
  });

  group('layer order — returning user (pattern exists)', () {
    test('verifyOtp → patternRequired → verifyPattern → biometric', () async {
      final mem = MemorySecureStorage();
      final first = makeCubit(mem: mem);
      await first.login('test@adawy.test', 'Test#1234');
      await first.verifyOtp('654321');
      await first.savePattern([0, 1, 4, 8]);
      await first.close();

      final cubit = makeCubit(mem: mem);
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('654321');
        await cubit.verifyPattern([0, 1, 4, 8]);
        cubit.skipBiometrics();
      });
      expect(seen, [
        AuthStatus.loading,
        AuthStatus.otpRequired,
        AuthStatus.loading,
        AuthStatus.patternRequired,
        AuthStatus.biometricRequired,
        AuthStatus.authenticated,
      ]);
      await cubit.close();
    });
  });

  group('order enforced — wrong input never advances', () {
    test('wrong password stops at error (no otpRequired)', () async {
      final cubit = makeCubit();
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'nope');
      });
      expect(seen, [AuthStatus.loading, AuthStatus.error]);
      await cubit.close();
    });

    test('wrong OTP stops at error (no pattern state)', () async {
      final cubit = makeCubit();
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('000000');
      });
      expect(seen.last, AuthStatus.error);
      expect(seen, isNot(contains(AuthStatus.patternSetup)));
      expect(seen, isNot(contains(AuthStatus.patternRequired)));
      await cubit.close();
    });

    test('short pattern rejected (no biometricRequired)', () async {
      final cubit = makeCubit();
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('654321');
        await cubit.savePattern([0, 1]);
      });
      expect(seen.last, AuthStatus.error);
      expect(seen, isNot(contains(AuthStatus.biometricRequired)));
      await cubit.close();
    });

    test('wrong pattern → error then back to patternRequired', () async {
      final mem = MemorySecureStorage();
      final setup = makeCubit(mem: mem);
      await setup.login('test@adawy.test', 'Test#1234');
      await setup.verifyOtp('654321');
      await setup.savePattern([0, 1, 4, 8]);
      await setup.close();

      final cubit = makeCubit(mem: mem);
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('654321');
        await cubit.verifyPattern([8, 4, 1, 0]);
      });
      expect(seen.sublist(seen.length - 2), [
        AuthStatus.error,
        AuthStatus.patternRequired,
      ]);
      expect(seen, isNot(contains(AuthStatus.biometricRequired)));
      await cubit.close();
    });

    test('no biometrics on device → authenticated via skip path', () async {
      final bio = FakeBio()
        ..canCheck = false
        ..supported = false;
      final cubit = makeCubit(bio: bio);
      final seen = await runFlow(cubit, () async {
        await cubit.login('test@adawy.test', 'Test#1234');
        await cubit.verifyOtp('654321');
        await cubit.savePattern([0, 1, 4, 8]);
        await cubit.useBiometrics();
      });
      expect(seen.last, AuthStatus.authenticated);
      await cubit.close();
    });
  });

  group('pattern hash is non-reversible', () {
    test('stored value never contains the raw pattern', () async {
      final store = SecureStorageService(MemorySecureStorage());
      const pattern = [0, 1, 4, 8];
      final hash = store.hashPattern(pattern);
      expect(hash, isNot(contains('0148')));
      expect(hash, isNot(contains('[0, 1, 4, 8]')));
      // CORE-HARDEN C3: salted PBKDF2 format s2$<saltB64>$<hashB64> —
      // versioned, non-reversible (one-way KDF, not the legacy polynomial)
      expect(hash, startsWith('s2\$'));
      expect(hash.split(r'$'), hasLength(3));
      // salted: two enrollments of the SAME pattern never share a stored
      // value (no fixed comparison target to rainbow-table)
      final second = store.hashPattern(pattern);
      expect(second, isNot(hash));
      expect(second.split(r'$')[2], isNot(hash.split(r'$')[2]));
      // round-trip through storage still verifies
      await store.savePattern(pattern);
      expect(await store.verifyPattern(pattern), isTrue);
      expect(await store.verifyPattern([0, 1, 4, 7]), isFalse);
    });
  });

  group('AuthConfig injection — no hardcoded demo secrets', () {
    // SEC-07 fixture — not a live credential; production demo literals live
    // in operator .env only.
    test('repo honors injected config, rejects the old demo values', () async {
      final cubit = makeCubit();
      final seen = await runFlow(cubit, () async {
        await cubit.login('fixture-demo@adawy.test', 'fixture-password-TEST');
      });
      expect(seen.last, AuthStatus.error);
      await cubit.close();
    });

    test(
      'demo failure maps to a stable code and leaks NO credentials (D2)',
      () async {
        final store = SecureStorageService(MemorySecureStorage());
        final repo = AuthRepository(store, testConfig, FakeBio());
        final r = await repo.login('x', 'y');
        expect(r.isLeft(), isTrue);
        r.fold((f) {
          expect(f.code, AuthErrorCode.invalidCredentials);
          expect(f.message, isNot(contains('test@adawy.test')));
          expect(f.message, isNot(contains('Test#1234')));
        }, (_) => fail('expected Left'));
      },
    );
  });
}
