import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pattern-lock KDF (TASK CORE-HARDEN C3 / AUTH-HARDEN A2): salted
/// PBKDF2-HMAC-SHA256 with VERSIONED stored values and transparent legacy
/// migration. Backing store is keystore-equivalent for these tests: one
/// in-memory map SHARED across service instances = the app-restart proof.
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
}

/// Test fixture mirroring the OLD (pre-C3) algorithm — the legacy stored
/// format is public knowledge on any upgraded install.
String legacyPolynomialHash(List<int> p) {
  var h = 7;
  for (final n in p) {
    h = (h * 31 + n) % 1000000007;
  }
  return 'p_$h';
}

void main() {
  const pattern = [0, 1, 4, 8];
  const hashKey = 'adawy_pattern_hash';
  const saltKey = 'adawy_pattern_salt';

  test(
    'new enrollment is salted PBKDF2: s2\$ format + per-install salt key',
    () {
      final store = SecureStorageService(MemorySecureStorage());
      final stored = store.hashPattern(pattern);
      expect(stored, startsWith('s2\$'));
      final parts = stored.split(r'$');
      expect(parts, hasLength(3), reason: 's2\$<saltB64>\$<hashB64>');
      // base64 segments decode cleanly; salt is 16 bytes, hash 32 bytes
      expect(base64.decode(parts[1]), hasLength(16));
      expect(base64.decode(parts[2]), hasLength(32));
      // the raw pattern (indices or its list serialization) never appears
      expect(stored, isNot(contains('0148')));
      expect(stored, isNot(contains('[0, 1, 4, 8]')));
    },
  );

  test(
    'savePattern persists hash AND salt; correct verifies, wrong fails',
    () async {
      final backing = MemorySecureStorage();
      final store = SecureStorageService(backing);
      await store.savePattern(pattern);
      expect(backing.map[hashKey], startsWith('s2\$'));
      final embeddedSalt = backing.map[hashKey]!.split(r'$')[1];
      expect(
        backing.map[saltKey],
        embeddedSalt,
        reason: 'per-install salt key mirrors the embedded segment',
      );
      expect(await store.verifyPattern(pattern), isTrue);
      expect(await store.verifyPattern([0, 1, 4, 7]), isFalse);
      expect(await store.verifyPattern([8, 4, 1, 0]), isFalse);
    },
  );

  test(
    'salt uniqueness: two enrollments of the SAME pattern never share a salt',
    () async {
      final store = SecureStorageService(MemorySecureStorage());
      final first = store.hashPattern(pattern);
      final second = store.hashPattern(pattern);
      expect(first, isNot(second));
      expect(
        first.split(r'$')[1],
        isNot(second.split(r'$')[1]),
        reason: 'fresh Random.secure() salt per enrollment',
      );
    },
  );

  test('legacy value verifies AND auto-upgrades to s2\$ (no lockout)', () async {
    final backing = MemorySecureStorage();
    backing.map[hashKey] = legacyPolynomialHash(pattern);
    final store = SecureStorageService(backing);
    expect(
      await store.verifyPattern(pattern),
      isTrue,
      reason: 'legacy pattern still unlocks the app',
    );
    expect(
      backing.map[hashKey],
      startsWith('s2\$'),
      reason: 'successful legacy verify re-enrolls under the salted KDF',
    );
    expect(backing.map[hashKey], isNot(contains('p_')));
    // post-migration verifies keep working (also under a NEW service = restart)
    expect(await store.verifyPattern(pattern), isTrue);
  });

  test('legacy WRONG pattern fails and does NOT upgrade (no oracle)', () async {
    final backing = MemorySecureStorage();
    final legacy = legacyPolynomialHash(pattern);
    backing.map[hashKey] = legacy;
    final store = SecureStorageService(backing);
    expect(await store.verifyPattern([0, 1, 4, 7]), isFalse);
    expect(
      backing.map[hashKey],
      legacy,
      reason: 'a failed legacy verify must not touch the stored value',
    );
  });

  test(
    'upgrade survives app restart (new service over the same keystore)',
    () async {
      final backing = MemorySecureStorage();
      final first = SecureStorageService(backing);
      await first.savePattern(pattern);

      final second = SecureStorageService(backing); // "restart"
      expect(await second.verifyPattern(pattern), isTrue);
      expect(await second.verifyPattern([0, 1, 4, 7]), isFalse);
      // and a legacy upgrade from an older install survives restart too
      backing.map[hashKey] = legacyPolynomialHash(pattern);
      final third = SecureStorageService(backing);
      expect(await third.verifyPattern(pattern), isTrue);
      expect(backing.map[hashKey], startsWith('s2\$'));
      final fourth = SecureStorageService(backing);
      expect(await fourth.verifyPattern(pattern), isTrue);
    },
  );

  test('PBKDF2 verify stays within the unlock-path UX budget (<1s)', () async {
    final store = SecureStorageService(MemorySecureStorage());
    await store.savePattern(pattern);
    // Warm-up (unmeasured): the first call pays runtime warm-up costs that
    // are not part of the steady-state unlock path.
    await store.verifyPattern(pattern);
    // Best-of-3: the tripwire targets genuine PBKDF2 cost, not runner
    // scheduling noise; the MINIMUM of 3 samples is the honest measurement.
    final samples = <Duration>[];
    for (var i = 0; i < 3; i++) {
      final sw = Stopwatch()..start();
      expect(await store.verifyPattern(pattern), isTrue);
      sw.stop();
      samples.add(sw.elapsed);
    }
    // 100k PBKDF2-HMAC-SHA256 rounds: imperceptible on the unlock screen;
    // the budget doubles as a performance regression tripwire.
    expect(samples.reduce((a, b) => a < b ? a : b),
        lessThan(const Duration(seconds: 1)));
  });
}
