/// Server row shapes for the chat cache (G4a) — snake_case PostgREST /
/// realtime payload maps parsed defensively (same discipline as
/// PackAdminQuote.fromMap: a malformed row never throws a raw TypeError).
library;

class ConversationEntity {
  final String id;
  final String companyId;
  final String customerId;
  final String status;
  final String mode;
  final String? assignedTo;
  final int? staffLastReadAt;
  final int? customerLastReadAt;
  final int? lastMessageAt;
  final int createdAt;
  final int updatedAt;

  const ConversationEntity({
    required this.id,
    required this.companyId,
    required this.customerId,
    required this.status,
    required this.mode,
    this.assignedTo,
    this.staffLastReadAt,
    this.customerLastReadAt,
    this.lastMessageAt,
    required this.createdAt,
    required this.updatedAt,
  });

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

  factory ConversationEntity.fromJson(Map<String, dynamic> m) =>
      ConversationEntity(
        id: _str(m['id']),
        companyId: _str(m['company_id']),
        customerId: _str(m['customer_id']),
        status: _str(m['status']),
        mode: _str(m['mode']),
        assignedTo: m['assigned_to']?.toString(),
        staffLastReadAt: _intOrNull(m['staff_last_read_at']),
        customerLastReadAt: _intOrNull(m['customer_last_read_at']),
        lastMessageAt: _intOrNull(m['last_message_at']),
        createdAt: _intOf(m['created_at']),
        updatedAt: _intOf(m['updated_at']),
      );
}

class MessageEntity {
  final String id;
  final String conversationId;
  final String companyId;

  /// null = ai/system.
  final String? senderId;
  final String senderRole;
  final String senderName;
  final String body;

  /// Client idempotency key (uuid) — the local send status hangs off it.
  final String? clientMessageId;
  final int createdAt;

  const MessageEntity({
    required this.id,
    required this.conversationId,
    required this.companyId,
    this.senderId,
    required this.senderRole,
    required this.senderName,
    required this.body,
    this.clientMessageId,
    required this.createdAt,
  });

  static String _str(Object? v) => v?.toString() ?? '';

  static int _intOf(Object? v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  factory MessageEntity.fromJson(Map<String, dynamic> m) => MessageEntity(
    id: _str(m['id']),
    conversationId: _str(m['conversation_id']),
    companyId: _str(m['company_id']),
    senderId: m['sender_id']?.toString(),
    senderRole: _str(m['sender_role']),
    // Policy (G4c cleanup, deliberate mirror of the server's
    // messages_fill_sender_name default): when the row carries no
    // sender_name, the server stores the email local-part — this parser
    // keeps whatever arrived verbatim; an EMPTY name renders as the
    // system/ai bubble (see MessageBubble), never a crash.
    senderName: _str(m['sender_name']),
    body: _str(m['body']),
    clientMessageId: m['client_message_id']?.toString(),
    createdAt: _intOf(m['created_at']),
  );
}
