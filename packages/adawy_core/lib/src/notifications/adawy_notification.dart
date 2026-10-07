import 'dart:convert';

/// One row of `public.notifications` as the live-read admin inboxes render
/// it (pack NOTIF 2B-2 / print NOTIF 2B-3; shared into adawy_core by P4).
/// The SELECT carries the full 7-column shape
/// (id, company_id, user_id, type, payload, read_at, created_at) but the
/// model parses only what the tile/page consumes — the rest is ignored
/// (same minimal-parse posture as the app admin quote models).
class AdawyNotification {
  final String id;
  final String type;

  /// The producer's jsonb payload (2A2 keys for the *_submitted producers:
  /// quote_id / ref / customer / contact). Decoded defensively — a
  /// malformed payload never throws, it degrades to an empty map.
  final Map<String, dynamic> payload;

  /// Null = unread (the client-side unreadCount's only signal).
  final DateTime? readAt;
  final DateTime createdAt;

  const AdawyNotification({
    required this.id,
    required this.type,
    required this.payload,
    required this.readAt,
    required this.createdAt,
  });

  factory AdawyNotification.fromMap(Map<String, dynamic> m) {
    // Defensive parsing, same policy as the app admin quote models:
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
    return AdawyNotification(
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

  AdawyNotification copyWith({DateTime? readAt}) => AdawyNotification(
    id: id,
    type: type,
    payload: payload,
    readAt: readAt,
    createdAt: createdAt,
  );
}
