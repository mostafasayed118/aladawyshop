import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Shared in-memory secure storage (TEST-HYGIENE wave, owner-approved
/// waiver, this wave only).
///
/// Verbatim-moved from dio_factory_test.dart /
/// secure_storage_pattern_test.dart (identical bodies, no deleteAll —
/// auth's TestMemoryStorage carries deleteAll separately).
class TestMemorySecureStorage extends FlutterSecureStorage {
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
