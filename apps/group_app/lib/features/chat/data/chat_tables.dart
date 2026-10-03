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
/// G2 drift index: every thread read (`messages` / `messagesPage` /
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
