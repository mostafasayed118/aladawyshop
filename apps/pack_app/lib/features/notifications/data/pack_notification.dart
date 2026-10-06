import 'dart:convert';

/// One row of `public.notifications` as the pack admin inbox renders it
/// (NOTIF 2B-2). The SELECT carries the full 7-column shape
/// (id, company_id, user_id, type, payload, read_at, created_at) but the
/// model parses only what the tile/page consumes — the rest is ignored
/// (same minimal-parse posture as PackAdminQuote/ContactAdminMessage).
class PackNotification {
  final String id;
  final String type;

  /// The producer's jsonb payload (2A2 keys for pack_quote_submitted:
  /// quote_id / ref / customer / contact). Decoded defensively — a
  /// malformed payload never throws, it degrades to an empty map.
  final Map<String, dynamic> payload;

  /// Null = unread (the client-side unreadCount's only signal).
  final DateTime? readAt;
  final DateTime createdAt;

  const PackNotification({
    required this.id,
    required this.type,
    required this.payload,
    required this.readAt,
    required this.createdAt,
  });

  factory PackNotification.fromMap(Map<String, dynamic> m) {
    // Defensive parsing, identical policy to PackAdminQuote.fromMap:
    // PostgREST shapes drift (jsonb as a string, timestamptz shapes) —
    // normalize here so callers only handle FormatException/DioException.
    Map<String, dynamic> payloadOf(Object? v) {
      if (v is Map) return Map<String, dynamic>.from(v);
      if (v is String && v.isNotEmpty) {
        try {
          final decoded = jsonDecode(v);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {
          // fall through to the empty map
        }
      }
      return const {};
    }

    DateTime? dateOf(Object? v) =>
        v == null ? null : DateTime.tryParse(v.toString());
    String str(Object? v) => v?.toString() ?? '';
    return PackNotification(
      id: str(m['id']),
      type: str(m['type']),
      payload: payloadOf(m['payload']),
      readAt: dateOf(m['read_at']),
      // A row without a parseable created_at sorts/group-defends on epoch —
      // never throws into the UI.
      createdAt:
          dateOf(m['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  PackNotification copyWith({DateTime? readAt}) => PackNotification(
    id: id,
    type: type,
    payload: payload,
    readAt: readAt,
    createdAt: createdAt,
  );
}
