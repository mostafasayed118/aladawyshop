import 'package:drift/drift.dart';

/// Local send state for outgoing messages. G4a ships the columns + keyed
/// helpers; the actual send flow (queue → server ack → status flip) lands
/// with the message tasks (G4b/G4c). Keyed by client_message_id, mirroring
/// the server's unique partial index (idempotency).
enum ChatSendStatus { sending, sent, failed }

/// Mirror of public.conversations (G4a migration) — cache only, no local
/// writes flow back to the server from here.
class ChatConversations extends Table {
  TextColumn get id => text()();
  TextColumn get companyId => text()();
  TextColumn get customerId => text()();
  TextColumn get status => text()();
  TextColumn get mode => text()();
  TextColumn get assignedTo => text().nullable()();
  IntColumn get staffLastReadAt => integer().nullable()();
  IntColumn get customerLastReadAt => integer().nullable()();
  IntColumn get lastMessageAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mirror of public.messages + the local-only send status.
///
/// G2 drift index: every thread read (`messagesPage` /
/// `messageCount` in chat_cache.dart) filters by conversationId and
/// orders by createdAt — without this index each thread open scans and
/// sorts the whole mirror.
@TableIndex(
  name: 'chat_messages_conversation_created',
  columns: {#conversationId, #createdAt},
)
class ChatMessages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId => text()();
  TextColumn get companyId => text()();
  TextColumn get senderId => text().nullable()();
  TextColumn get senderRole => text()();
  TextColumn get senderName => text()();
  TextColumn get body => text()();
  TextColumn get clientMessageId => text().nullable()();
  IntColumn get createdAt => integer()();

  /// sending | sent | failed — local-only (G4a v1).
  TextColumn get sendStatus => textEnum<ChatSendStatus>()();

  @override
  Set<Column> get primaryKey => {id};
}

/// NOTIF 2B-1 (schema v3): mirror of public.notifications — a CACHE only
/// (the server is the source of truth; RLS `user_id = auth.uid()` gates
/// every read). Column shapes mirror the server exactly: epoch-ms bigint
/// stamps as local ints, jsonb `payload` rides as its TEXT encoding, and
/// `company_id` is nullable exactly like the client mirror needs (the
/// server column is NOT NULL, but the entity parse stays defensive).
/// Writers: the sync transport (server fetch) and the realtime feed — the
/// only local-to-server write is the read receipt via the
/// `mark_notifications_read` RPC, never a direct table write.
@DataClassName('NotificationRow')
@TableIndex(
  name: 'chat_notifications_user_created_idx',
  columns: {#userId, #createdAt},
)
class ChatNotifications extends Table {
  /// Server uuid PK.
  TextColumn get id => text()();

  TextColumn get companyId => text().nullable()();

  TextColumn get userId => text()();

  /// 'chat_message' today — the string is the UI discriminator; no enum
  /// yet (mirrors the server's free-form type column).
  TextColumn get type => text()();

  /// jsonb mirrored as TEXT (its JSON encoding; the server default '{}'
  /// rides along). The consumer decodes per [NotificationRow.payload].
  TextColumn get payload => text().withDefault(const Constant('{}'))();

  /// Epoch-ms read receipt; NULL = unread (server bigint NULL).
  IntColumn get readAt => integer().nullable()();

  /// Epoch-ms creation stamp (server bigint).
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
