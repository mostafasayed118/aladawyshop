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
      // AUDIT 2026-10-04b #3: this catch used to be indistinguishable from
      // a swallow — a storage/backend failure reading the session. Codes
      // only, never the token.
      AdawyLog.error(
        'code=shop.auth.jwt_storage_failed — session/token read threw; '
        'member JWT unavailable (ownerless-quote posture)',
        context: 'shop.shop_auth_uid',
      );
      return null;
    }
  }

  /// The auth uid, or null when signed out / demo-gated / malformed token.
  /// Never throws — attribution is best-effort, submission must not block.
  ///
  /// AUDIT 2026-10-04b #3: the two failure FAMILIES are now distinguished
  /// in the diagnostic channel (returns were always null either way):
  /// storage failure (error) vs a token that is present but undecodable
  /// (warning). A demo-gate token / missing sub stays SILENT null — that
  /// is a normal shape, not an anomaly.
  Future<String?> uid() async {
    final String? token;
    try {
      if (!await hasSupabaseSession()) return null;
      token = await this.token();
    } catch (_) {
      AdawyLog.error(
        'code=shop.auth.uid_storage_failed — session/token read threw; '
        'attribution skipped',
        context: 'shop.shop_auth_uid',
      );
      return null;
    }
    if (token == null) return null;
    try {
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
      AdawyLog.warning(
        'code=shop.auth.uid_jwt_malformed — token present but the JWT '
        'decode threw; attribution skipped',
        context: 'shop.shop_auth_uid',
      );
      return null;
    }
  }
}
