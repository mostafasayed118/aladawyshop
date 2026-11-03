import 'package:drift/drift.dart';

import 'chat_database.dart';
import 'chat_models.dart';
import 'chat_tables.dart';

/// Local chat cache (G4a v1): mirror server rows into Drift, key the local
/// send status by client_message_id. The realtime service and the local
/// send path are the writers; the inbox/thread cubits read through the
/// helpers below (full list for the inbox, paged reads for the thread).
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

  /// Flip the local send status on the row carrying [clientMessageId]  the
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

  /// Inbox read: newest activity first, bounded to the most recent 200
  /// conversations so a long-lived cache never turns into an unbounded read.
  Future<List<ChatConversation>> conversations() =>
      (db.select(db.chatConversations)
            ..orderBy([(tbl) => OrderingTerm.desc(tbl.lastMessageAt)])
            ..limit(200))
          .get();

  /// Advance-only lastMessageAt patch: never regress a newer stamp. Lives in
  /// the data layer so presentation never builds a Drift [Value].
  ChatConversation patchLastMessageAt(ChatConversation c, int createdAtMs) {
    final last = c.lastMessageAt;
    if (last != null && last >= createdAtMs) return c;
    return c.copyWith(lastMessageAt: Value(createdAtMs));
  }

  /// GROUP-BADGE: live unread counts per conversation  conversation id →
  /// count of customer messages newer than the conversation's
  /// staff_last_read_at (epoch-ms; a NULL stamp counts every customer
  /// message). ONE watch query, readsFrom covers both chat tables so any
  /// message insert or conversation read-stamp update re-emits. Conversations
  /// with zero unread are ABSENT from the map (not zero-valued)  the nav
  /// badge sums the map and hides itself on an empty/zero sum.
  Stream<Map<String, int>> watchUnreadCounts() {
    final query = db.customSelect(
      'SELECT m.conversation_id AS cid, COUNT(*) AS unread '
      'FROM chat_messages m '
      'JOIN chat_conversations c ON c.id = m.conversation_id '
      "WHERE m.sender_role = 'customer' AND "
      '(c.staff_last_read_at IS NULL OR m.created_at > c.staff_last_read_at) '
      'GROUP BY m.conversation_id',
      readsFrom: {db.chatMessages, db.chatConversations},
    );
    return query.watch().map(
      (rows) => {
        for (final row in rows)
          row.read<String>('cid'): row.read<int>('unread'),
      },
    );
  }

  /// UX3b: the latest message per conversation  ONE query. Each row is
  /// pinned to its conversation's newest (created_at, id) by the correlated
  /// subquery (the same composite total order [messagesPage] uses; the
  /// thread-read index covers the inner probe). Read-only: no DDL, no
  /// schema change. Feeds the inbox previews  an empty result simply means
  /// no conversation carries messages yet (tiles render the fallback).
  Future<List<ChatMessage>> latestMessages() async {
    final rows = await db
        .customSelect(
          'SELECT * FROM chat_messages m WHERE m.id = ('
          'SELECT id FROM chat_messages WHERE conversation_id = '
          'm.conversation_id ORDER BY created_at DESC, id DESC LIMIT 1)',
          readsFrom: {db.chatMessages},
        )
        .get();
    return [
      for (final row in rows)
        ChatMessage(
          id: row.read('id'),
          conversationId: row.read('conversation_id'),
          companyId: row.read('company_id'),
          senderId: row.readNullable('sender_id'),
          senderRole: row.read('sender_role'),
          senderName: row.read('sender_name'),
          body: row.read('body'),
          clientMessageId: row.readNullable('client_message_id'),
          createdAt: row.read('created_at'),
          sendStatus: ChatSendStatus.values.byName(row.read('send_status')),
        ),
    ];
  }

  /// Page size for the paged thread read  the thread view loads the LAST
  /// page first and walks backwards via [loadEarlierMessages] in the cubit.
  static const messagePageSize = 50;

  /// One page of [conversationId]'s messages, ASCENDING (the thread order),
  /// taken from the newest `limit` rows strictly before the COMPOSITE cursor
  /// ([beforeCreatedAtMs], [beforeId]) in the (createdAt DESC, id DESC) total
  /// order (null cursor = the newest page). The DESC+limit select reads only
  /// the tail of the thread; the reversal restores the cache-ascending
  /// contract.
  ///
  /// WHY COMPOSITE (PACK-GROUP-VERIFY): a scalar createdAt cursor silently
  /// drops rows TIED at the page boundary (same-millisecond stamps  the
  /// pull-paging lesson: a scalar cursor skips every tied row). The
  /// (createdAt, id) pair is a total order, so a page boundary can never
  /// duplicate or skip a row. A null [beforeId] degrades to the pure
  /// timestamp bound (used by direct count probes).
  Future<List<ChatMessage>> messagesPage(
    String conversationId, {
    int limit = messagePageSize,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async {
    final rows =
        await (db.select(db.chatMessages)
              ..where(
                (tbl) =>
                    tbl.conversationId.equals(conversationId) &
                    _beforeCursor(tbl, beforeCreatedAtMs, beforeId),
              )
              ..orderBy([
                (tbl) => OrderingTerm.desc(tbl.createdAt),
                (tbl) => OrderingTerm.desc(tbl.id),
              ])
              ..limit(limit))
            .get();
    return rows.reversed.toList();
  }

  /// How many messages [conversationId] exist strictly before the composite
  /// cursor (or in total when null)  the has-more signal for the thread's
  /// load-more affordance. Same total order as [messagesPage].
  Future<int> messageCount(
    String conversationId, {
    int? beforeCreatedAtMs,
    String? beforeId,
  }) {
    final countExp = db.chatMessages.id.count();
    final query = db.chatMessages.selectOnly()
      ..addColumns([countExp])
      ..where(
        db.chatMessages.conversationId.equals(conversationId) &
            _beforeCursor(db.chatMessages, beforeCreatedAtMs, beforeId),
      );
    return query.getSingle().then((r) => r.read(countExp) ?? 0);
  }

  Expression<bool> _beforeCursor(
    ChatMessages tbl,
    int? beforeCreatedAtMs,
    String? beforeId,
  ) {
    if (beforeCreatedAtMs == null) return const Constant(true);
    final strict = tbl.createdAt.isSmallerThanValue(beforeCreatedAtMs);
    final id = beforeId;
    if (id == null) return strict;
    return strict |
        (tbl.createdAt.equals(beforeCreatedAtMs) &
            tbl.id.isSmallerThanValue(id));
  }

  Future<ChatMessage?> messageByClientMessageId(String clientMessageId) =>
      (db.select(db.chatMessages)
            ..where((tbl) => tbl.clientMessageId.equals(clientMessageId)))
          .getSingleOrNull();

  Future<void> clear() async {
    await db.delete(db.chatMessages).go();
    await db.delete(db.chatConversations).go();
  }
}
