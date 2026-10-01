import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';

/// Who the chat session belongs to — decoded from the access-token claims
/// (Supabase access JWTs carry `sub`, `email` and `user_metadata`), so the
/// UI never needs a network round-trip to render identity.
class ChatIdentity {
  final String userId;
  final String email;
  final String displayName;

  const ChatIdentity({
    required this.userId,
    required this.email,
    required this.displayName,
  });
}

/// Session boundary for group chat accounts (G4a) — mirrors the
/// `SupabasePackAdminAuth` pattern (pack_app Task 5.7): the access token
/// lives in secure storage, `restore()` re-mints it via the refresh grant,
/// `signOut()` revokes server-side (best effort) and wipes local state.
abstract class ChatAuthBoundary {
  /// Re-mints a session from the stored refresh token. Returns the identity
  /// when the app can proceed signed-in; null when signed out (also on any
  /// storage/refresh failure — chat is an opt-in surface, never a blocker).
  Future<ChatIdentity?> restore();

  /// Revokes server-side (best effort) and wipes local session state.
  Future<void> signOut();

  /// Current access token, or null when signed out. Realtime + REST calls
  /// ride on it.
  Future<String?> accessToken();

  /// Identity decoded from the current token (offline), null when absent.
  Future<ChatIdentity?> identity();
}

/// Production implementation over [SupabaseAuthClient] + secure storage.
class SupabaseChatAuthBoundary implements ChatAuthBoundary {
  final SupabaseAuthClient _auth;
  final SecureStorageService _storage;
  String? _accessToken;

  SupabaseChatAuthBoundary({
    required SupabaseAuthClient authClient,
    required SecureStorageService secureStorage,
  }) : _auth = authClient,
       _storage = secureStorage;

  @override
  Future<ChatIdentity?> restore() async {
    try {
      if (!await _storage.isSupabaseSession()) return null;
      final refresh = await _storage.refreshToken();
      if (refresh == null || refresh.isEmpty) return null;
      final session = await _auth.refresh(refreshToken: refresh);
      if (session.accessToken.isEmpty) return null;
      _accessToken = session.accessToken;
      await _storage.saveSupabaseSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      return ChatIdentityDecoder.decode(session.accessToken);
    } catch (_) {
      // Storage/refresh trouble = signed out, never a chat blocker.
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut(accessToken: _accessToken ?? '');
    _accessToken = null;
    // group_app keeps nothing else in secure storage — the chat session is
    // the only resident, so a full clear is exactly a sign-out.
    await _storage.clear();
  }

  @override
  Future<String?> accessToken() async => _accessToken;

  @override
  Future<ChatIdentity?> identity() async {
    final token = _accessToken;
    if (token == null) return null;
    return ChatIdentityDecoder.decode(token);
  }
}

/// JWT payload decoder — deliberately tolerant: a malformed token decodes to
/// null (signed out) instead of throwing into the UI.
class ChatIdentityDecoder {
  static ChatIdentity? decode(String accessToken) {
    try {
      final parts = accessToken.split('.');
      if (parts.length < 2) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payload =
          jsonDecode(utf8.decode(base64Url.decode(normalized))) as Map;
      final meta = payload['user_metadata'];
      return ChatIdentity(
        userId: (payload['sub'] as String?) ?? '',
        email: (payload['email'] as String?) ?? '',
        displayName: meta is Map
            ? ((meta['display_name'] as String?) ?? '')
            : '',
      );
    } catch (_) {
      return null;
    }
  }
}
