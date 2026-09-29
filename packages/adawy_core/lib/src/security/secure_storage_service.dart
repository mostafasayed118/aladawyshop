import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Facade over secure storage — single entry for tokens/2FA/pattern.
/// High-security: all secrets stay in platform keystore/keychain.
class SecureStorageService {
  final FlutterSecureStorage _s;
  SecureStorageService([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();

  static const _token = 'adawy_token';
  static const _refresh = 'adawy_refresh';
  static const _otpVerified = 'adawy_otp_verified';
  static const _patternHash = 'adawy_pattern_hash';
  static const _bioEnabled = 'adawy_bio_enabled';

  Future<void> saveSession(String token) async {
    await _s.write(key: _token, value: token);
    await _s.write(key: _refresh, value: 'refresh_${DateTime.now().millisecondsSinceEpoch}');
  }

  Future<String?> token() => _s.read(key: _token);
  Future<void> setOtpVerified(bool v) => _s.write(key: _otpVerified, value: v ? '1' : '0');
  Future<bool> isOtpVerified() async => (await _s.read(key: _otpVerified)) == '1';

  // Simple non-reversible hash for demo (real app: argon2/HSM).
  String hashPattern(List<int> p) {
    var h = 7;
    for (final n in p) {
      h = (h * 31 + n) % 1000000007;
    }
    return 'p_$h';
  }

  Future<void> savePattern(List<int> p) => _s.write(key: _patternHash, value: hashPattern(p));
  Future<bool> verifyPattern(List<int> p) async => (await _s.read(key: _patternHash)) == hashPattern(p);
  Future<bool> hasPattern() async => (await _s.read(key: _patternHash)) != null;

  Future<void> setBio(bool v) => _s.write(key: _bioEnabled, value: v ? '1' : '0');
  Future<bool> isBioEnabled() async => (await _s.read(key: _bioEnabled)) == '1';

  Future<void> clear() => _s.deleteAll();
}
