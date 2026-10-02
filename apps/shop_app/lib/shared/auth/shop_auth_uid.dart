import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';

/// Auth-uid seam for the shop stack — same family as group_app's
/// `ChatAuthBoundary.accessToken`: the session lives in secure storage and
/// the uid decodes OFFLINE from the access JWT's `sub` claim. No network,
/// no Supabase round-trip (mirrors `ChatIdentityDecoder`).
///
/// A demo-gate token (`demo_jwt_…`) is not a JWT: it decodes to null, so a
/// demo session submits ownerless quotes — exactly what the server's
/// NULL-tolerant `user_id` accepts (20261004000000_quotes_owner.sql).
///
/// Functions (not the storage object) are injected so tests fake the seam
/// without touching the platform channel behind FlutterSecureStorage.
class ShopAuthUid {
  final Future<bool> Function() hasSupabaseSession;
  final Future<String?> Function() token;

  ShopAuthUid({required this.hasSupabaseSession, required this.token});

  /// Production wiring over [SecureStorageService] (tear-offs — no eager IO).
  factory ShopAuthUid.fromStorage(SecureStorageService storage) => ShopAuthUid(
    hasSupabaseSession: storage.isSupabaseSession,
    token: storage.token,
  );

  /// The signed-in member JWT (QUOTES-LIFECYCLE R4), or null when signed
  /// out / demo-gated / storage failure. Never throws — same posture as
  /// [uid]: the lifecycle read-back is best-effort.
  Future<String?> memberJwt() async {
    try {
      if (!await hasSupabaseSession()) return null;
      return await token();
    } catch (_) {
      return null;
    }
  }

  /// The auth uid, or null when signed out / demo-gated / malformed token.
  /// Never throws — attribution is best-effort, submission must not block.
  Future<String?> uid() async {
    try {
      if (!await hasSupabaseSession()) return null;
      final token = await this.token();
      if (token == null) return null;
      final parts = token.split('.');
      if (parts.length < 2) return null;
      final payload =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
              )
              as Map;
      final sub = payload['sub'];
      return sub is String && sub.isNotEmpty ? sub : null;
    } catch (_) {
      return null;
    }
  }
}
