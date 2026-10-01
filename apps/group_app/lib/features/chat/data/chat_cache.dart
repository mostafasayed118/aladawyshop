import 'package:drift/drift.dart';

import 'chat_database.dart';
import 'chat_models.dart';
import 'chat_tables.dart';

/// Local chat cache (G4a v1): mirror server rows into Drift, key the local
/// send status by client_message_id. Read helpers exist for the inbox task
/// (G4c); today the realtime service is the only writer.
class ChatCache {
  final ChatDatabase db;

  ChatCache(this.db);

  Future<void> upsertConversation(ConversationEntity e) => db
      .into(db.chatConversations)
      .insertOnConflictUpdate(
        ChatConversationsCompanion.insert(
          id: e.id,
          companyId: e.companyId,
          customerId: e.customerId,
          status: e.status,
          mode: e.mode,
          assignedTo: Value(e.assignedTo),
          staffLastReadAt: Value(e.staffLastReadAt),
          customerLastReadAt: Value(e.customerLastReadAt),
          lastMessageAt: Value(e.lastMessageAt),
          createdAt: e.createdAt,
          updatedAt: e.updatedAt,
        ),
      );

  Future<void> upsertMessage(
    MessageEntity e, {
    ChatSendStatus status = ChatSendStatus.sent,
  }) => db
      .into(db.chatMessages)
      .insertOnConflictUpdate(
        ChatMessagesCompanion.insert(
          id: e.id,
          conversationId: e.conversationId,
          companyId: e.companyId,
          senderId: Value(e.senderId),
          senderRole: e.senderRole,
          senderName: e.senderName,
          body: e.body,
          clientMessageId: Value(e.clientMessageId),
          createdAt: e.createdAt,
          sendStatus: status,
        ),
      );

  /// Flip the local send status on the row carrying [clientMessageId] — the
  /// idempotency key the server dedups on (unique partial index).
  ///
  /// The ABSENT-row no-op is POLICY, not a gap (G4b-SEND-STATUS): no local
  /// echo means no placeholder row exists before the realtime insert lands,
  /// so a send verdict racing the feed legitimately finds nothing to mark —
  /// the feed is authoritative for arrivals (its insert writes `sent`).
  /// Never turn this into an upsert/placeholder write.
  Future<void> markSendStatus({
    required String clientMessageId,
    required ChatSendStatus status,
  }) async {
    final row = await messageByClientMessageId(clientMessageId);
    if (row == null) return;
    await (db.update(db.chatMessages)
          ..where((tbl) => tbl.clientMessageId.equals(clientMessageId)))
        .write(ChatMessagesCompanion(sendStatus: Value(status)));
  }

  Future<List<ChatConversation>> conversations() =>
      db.select(db.chatConversations).get();

  Future<List<ChatMessage>> messages(String conversationId) =>
      (db.select(db.chatMessages)
            ..where((tbl) => tbl.conversationId.equals(conversationId))
            ..orderBy([(tbl) => OrderingTerm.asc(tbl.createdAt)]))
          .get();

  Future<ChatMessage?> messageByClientMessageId(String clientMessageId) =>
      (db.select(db.chatMessages)
            ..where((tbl) => tbl.clientMessageId.equals(clientMessageId)))
          .getSingleOrNull();

  Future<void> clear() async {
    await db.delete(db.chatMessages).go();
    await db.delete(db.chatConversations).go();
  }
}
