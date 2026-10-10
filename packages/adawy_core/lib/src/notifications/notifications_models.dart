/// Server row shape for the notifications cache (NOTIF N-DATA) — snake_case
/// PostgREST / realtime payload maps parsed defensively (same discipline as
/// group chat's entities: a malformed row never throws a raw TypeError).
library;

import 'dart:convert';

/// Mirror of one public.notifications row. `payload` is kept as its TEXT
/// encoding (the drift column is jsonb-as-text); `read_at`/`created_at` are
/// epoch-ms ints exactly like the server's bigint columns.
class NotificationEntity {
  final String id;
  final String? companyId;
  final String userId;
  final String type;

  /// The jsonb payload's JSON text ('{}' when absent/malformed — the server
  /// default). The consumer decodes per `type`.
  final String payloadJson;
  final int? readAt;
  final int createdAt;

  const NotificationEntity({
    required this.id,
    this.companyId,
    required this.userId,
    required this.type,
    required this.payloadJson,
    required this.readAt,
    required this.createdAt,
  });

  bool get isUnread => readAt == null;

  static String _str(Object? v) => v?.toString() ?? '';

  static int _intOf(Object? v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static int? _intOrNull(Object? v) {
    if (v == null) return null;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  /// jsonb arrives DECODED (an object) from PostgREST and realtime — store
  /// its JSON text; a pre-encoded string rides through; anything else
  /// (null/absent/malformed) falls back to the server's '{}' default.
  static String _payloadText(Object? v) {
    if (v is String && v.isNotEmpty) return v;
    if (v is Map || v is List) return jsonEncode(v);
    return '{}';
  }

  factory NotificationEntity.fromJson(Map<String, dynamic> m) =>
      NotificationEntity(
        id: _str(m['id']),
        companyId: m['company_id']?.toString(),
        userId: _str(m['user_id']),
        type: _str(m['type']),
        payloadJson: _payloadText(m['payload']),
        readAt: _intOrNull(m['read_at']),
        createdAt: _intOf(m['created_at']),
      );
}
