import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';
import 'package:pointycastle/macs/hmac.dart';

/// Facade over secure storage  single entry for tokens/2FA/pattern.
/// High-security: all secrets stay in platform keystore/keychain.
class SecureStorageService {
  final FlutterSecureStorage _s;
  SecureStorageService([FlutterSecureStorage? s])
    : _s = s ?? const FlutterSecureStorage();

  static const _token = 'adawy_token';
  static const _refresh = 'adawy_refresh';
  static const _otpVerified = 'adawy_otp_verified';
  static const _patternHash = 'adawy_pattern_hash';
  static const _patternSalt = 'adawy_pattern_salt';
  static const _bioEnabled = 'adawy_bio_enabled';
  static const _sessionKind = 'adawy_session_kind';

  // --- Pattern lock (CORE-HARDEN C3 / AUTH-HARDEN A2) ---
  //
  // Stored format is VERSIONED:
  //   legacy: `p_<polynomial int>`              (saltless, weak  migrated)
  //   current: `s2$<saltB64>$<hashB64>`          (PBKDF2-HMAC-SHA256, salted)
  //
  // RESIDUAL (accepted, device-local): the FIRST verify of a legacy value
  // still runs the old weak polynomial comparison once  that single
  // comparison exposes nothing beyond what the legacy format already
  // exposed; on success the value is re-enrolled immediately under the
  // salted KDF so the weak format never persists after a correct unlock.
  // A failed legacy verify leaves the value untouched (no lockout, no
  // upgrade-on-failure oracle).

  /// PBKDF2 iteration count. 100k per the approved design; a verify runs
  /// only on the unlock path (user-entered 4+ point pattern), where tens of
  /// milliseconds are imperceptible  measured in the suite
  /// (secure_storage_pattern_test.dart asserts a <1s UX budget).
  static const _kdfIterations = 100000;
  static const _kdfKeyLength = 32;
  static const _saltLength = 16;
  static const _versionTag = 's2\$';

  /// Demo gate token: NOT a JWT, deliberately recognisable so nothing mistakes
  /// it for a usable session.
  static const demoTokenPrefix = 'demo_jwt_';
  static const sessionKindSupabase = 'supabase';
  static const sessionKindDemo = 'demo';

  Future<void> saveSession(String token) async {
    await _s.write(key: _token, value: token);
    await _s.write(
      key: _refresh,
      value: 'refresh_${DateTime.now().millisecondsSinceEpoch}',
    );
    await _s.write(key: _sessionKind, value: sessionKindDemo);
  }

  /// Persists a real Supabase session. [accessToken] is a JWT the API accepts;
  /// [refreshToken] lets the app mint a new one without re-prompting.
  Future<void> saveSupabaseSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _s.write(key: _token, value: accessToken);
    await _s.write(key: _refresh, value: refreshToken);
    await _s.write(key: _sessionKind, value: sessionKindSupabase);
  }

  /// True when the stored session came from Supabase (a real JWT), false for
  /// the demo gate or no session at all.
  Future<bool> isSupabaseSession() async =>
      (await _s.read(key: _sessionKind)) == sessionKindSupabase;

  Future<String?> refreshToken() => _s.read(key: _refresh);

  Future<String?> token() => _s.read(key: _token);
  Future<void> setOtpVerified(bool v) =>
      _s.write(key: _otpVerified, value: v ? '1' : '0');
  Future<bool> isOtpVerified() async =>
      (await _s.read(key: _otpVerified)) == '1';

  // --- OTP attempt guard (P3, 2026-10-07) ---
  //
  // Per-install wrong-code counter + lockout timestamp for the OTP layer.
  // Storage only  the policy (5 consecutive failures -> cooldown) lives in
  // adawy_auth's AuthRepository. Reset on success.
  static const _otpFailCount = 'adawy_otp_fail_count';
  static const _otpLockedUntil = 'adawy_otp_locked_until';

  /// Increments the consecutive-wrong-OTP counter and returns the new value.
  Future<int> incrementOtpFailCount() async {
    final n = (int.tryParse(await _s.read(key: _otpFailCount) ?? '') ?? 0) + 1;
    await _s.write(key: _otpFailCount, value: '$n');
    return n;
  }

  /// Lockout deadline written when the attempt limit trips; null = unlocked.
  Future<DateTime?> otpLockedUntil() async {
    final ms = int.tryParse(await _s.read(key: _otpLockedUntil) ?? '');
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setOtpLockedUntil(DateTime until) =>
      _s.write(key: _otpLockedUntil, value: '${until.millisecondsSinceEpoch}');

  /// Success (or elapsed cooldown): counter back to zero, lock removed.
  /// `write(value: null)` deletes the key (flutter_secure_storage contract,
  /// mirrored by the in-memory test fakes).
  Future<void> resetOtpGuard() async {
    await _s.write(key: _otpFailCount, value: '0');
    await _s.write(key: _otpLockedUntil, value: null);
  }

  // --- Pattern attempt guard (E5, mirrors the OTP guard) ---
  //
  // Per-install wrong-pattern counter + lockout timestamp. The policy
  // (5 consecutive failures -> cooldown) lives in adawy_auth's AuthCubit;
  // reset on success. Separate keys from the OTP guard so the two layers
  // never share a counter.
  static const _patternFailCount = 'adawy_pattern_fail_count';
  static const _patternLockedUntil = 'adawy_pattern_locked_until';

  /// Increments the consecutive-wrong-pattern counter, returns the new value.
  Future<int> incrementPatternFailCount() async {
    final n =
        (int.tryParse(await _s.read(key: _patternFailCount) ?? '') ?? 0) + 1;
    await _s.write(key: _patternFailCount, value: '$n');
    return n;
  }

  /// Lockout deadline written when the attempt limit trips; null = unlocked.
  Future<DateTime?> patternLockedUntil() async {
    final ms = int.tryParse(await _s.read(key: _patternLockedUntil) ?? '');
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setPatternLockedUntil(DateTime until) => _s.write(
    key: _patternLockedUntil,
    value: '${until.millisecondsSinceEpoch}',
  );

  /// Success (or elapsed cooldown): counter back to zero, lock removed.
  Future<void> resetPatternGuard() async {
    await _s.write(key: _patternFailCount, value: '0');
    await _s.write(key: _patternLockedUntil, value: null);
  }

  // Salted PBKDF2-HMAC-SHA256 (non-reversible, rainbow-table resistant):
  // every enrollment generates a FRESH 16-byte Random.secure() salt, so two
  // enrollments of the same pattern never share a stored value.
  String hashPattern(List<int> p) {
    final salt = Uint8List(_saltLength);
    final rng = Random.secure();
    for (var i = 0; i < _saltLength; i++) {
      salt[i] = rng.nextInt(256);
    }
    final hash = _derivePatternKey(p, salt);
    return '$_versionTag${base64.encode(salt)}\$${base64.encode(hash)}';
  }

  /// Legacy saltless polynomial (pre-C3 format)  kept ONLY to verify and
  /// migrate old stored values; never written anymore.
  static String _legacyHashPattern(List<int> p) {
    var h = 7;
    for (final n in p) {
      h = (h * 31 + n) % 1000000007;
    }
    return 'p_$h';
  }

  static Uint8List _derivePatternKey(List<int> p, Uint8List salt) {
    final password = Uint8List.fromList(utf8.encode(p.join(',')));
    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, _kdfIterations, _kdfKeyLength));
    final out = Uint8List(_kdfKeyLength);
    derivator.deriveKey(password, 0, out, 0);
    return out;
  }

  static bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  Future<void> savePattern(List<int> p) async {
    final value = hashPattern(p);
    await _s.write(key: _patternHash, value: value);
    // Per-install salt record (C3 design): mirrors the salt embedded in the
    // stored value  the embedded segment is authoritative.
    // String.split with a String pattern is LITERAL (no regex)  split on '$'.
    await _s.write(key: _patternSalt, value: value.split(r'$')[1]);
  }

  Future<bool> verifyPattern(List<int> p) async {
    final stored = await _s.read(key: _patternHash);
    if (stored == null || stored.isEmpty) return false;
    if (stored.startsWith(_versionTag)) {
      final parts = stored.split(r'$');
      if (parts.length != 3) return false;
      final salt = base64.decode(parts[1]);
      final expected = base64.decode(parts[2]);
      return _constantTimeEquals(_derivePatternKey(p, salt), expected);
    }
    // Legacy migration: verify the weak polynomial once; on SUCCESS
    // re-enroll immediately under the salted KDF (key stays unlockable,
    // never locked out). On failure leave everything untouched.
    if (stored == _legacyHashPattern(p)) {
      await savePattern(p);
      return true;
    }
    return false;
  }

  Future<bool> hasPattern() async => (await _s.read(key: _patternHash)) != null;

  Future<void> setBio(bool v) =>
      _s.write(key: _bioEnabled, value: v ? '1' : '0');
  Future<bool> isBioEnabled() async => (await _s.read(key: _bioEnabled)) == '1';

  Future<void> clear() => _s.deleteAll();
}
