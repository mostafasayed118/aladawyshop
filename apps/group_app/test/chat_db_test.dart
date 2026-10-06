import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/chat_tables.dart';

/// G4a cache gate. AGENTS restart-test lesson: a FILE database in systemTemp
/// is the only proof that survives a close/reopen — memory DBs prove nothing.
ConversationEntity _conversation({String id = 'c1'}) => ConversationEntity(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: 'queued',
  mode: 'ai',
  createdAt: 1000,
  updatedAt: 1000,
);

MessageEntity _message({
  String id = 'm1',
  String clientMessageId = 'cm-1',
  int createdAt = 1000,
}) => MessageEntity(
  id: id,
  conversationId: 'c1',
  companyId: 'group',
  senderId: 'cust-1',
  senderRole: 'customer',
  senderName: 'Mustafa',
  body: 'hello',
  clientMessageId: clientMessageId,
  createdAt: createdAt,
);

/// HYGIENE-F3: the unbounded `messages()` is deleted — full-list reads in
/// these tests go through the paged path with a limit larger than any
/// fixture (identical rows, identical ascending order).
Future<List<ChatMessage>> _allMessages(
  ChatCache cache,
  String conversationId,
) => cache.messagesPage(conversationId, limit: 1000);

void main() {
  late Directory tempDir;
  late String dbPath;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('group_chat_test');
    dbPath = '${tempDir.path}/cache.sqlite';
  });

  tearDown(() {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('file DB survives close/reopen — rows land intact', () async {
    final db = openChatDatabase(path: dbPath);
    final cache = ChatCache(db);
    await cache.upsertConversation(_conversation());
    await cache.upsertMessage(_message());
    await db.close();

    final db2 = openChatDatabase(path: dbPath);
    final cache2 = ChatCache(db2);
    final convs = await cache2.conversations();
    final msgs = await _allMessages(cache2, 'c1');
    expect(convs, hasLength(1));
    expect(convs.single.status, 'queued');
    expect(msgs.single.body, 'hello');
    expect(msgs.single.sendStatus, ChatSendStatus.sent);
    await db2.close();
  });

  test('message ordering by createdAt ascending', () async {
    final db = openChatDatabase(path: dbPath);
    final cache = ChatCache(db);
    await cache.upsertMessage(_message(id: 'm2', createdAt: 2000));
    await cache.upsertMessage(_message(id: 'm1', createdAt: 1000));
    final msgs = await _allMessages(cache, 'c1');
    expect(msgs.map((m) => m.id).toList(), ['m1', 'm2']);
    await db.close();
  });

  test(
    'markSendStatus flips only the keyed row; unknown key is a no-op',
    () async {
      final db = openChatDatabase(path: dbPath);
      final cache = ChatCache(db);
      await cache.upsertMessage(_message(id: 'm1', clientMessageId: 'cm-1'));
      await cache.upsertMessage(
        _message(id: 'm2', clientMessageId: 'cm-2'),
        status: ChatSendStatus.sending,
      );

      await cache.markSendStatus(
        clientMessageId: 'cm-1',
        status: ChatSendStatus.failed,
      );
      await cache.markSendStatus(
        clientMessageId: 'nope',
        status: ChatSendStatus.sent,
      );

      final m1 = await cache.messageByClientMessageId('cm-1');
      final m2 = await cache.messageByClientMessageId('cm-2');
      expect(m1!.sendStatus, ChatSendStatus.failed);
      expect(m2!.sendStatus, ChatSendStatus.sending);
      await db.close();
    },
  );

  test('upsert same id updates in place (no duplicate rows)', () async {
    final db = openChatDatabase(path: dbPath);
    final cache = ChatCache(db);
    await cache.upsertMessage(_message(id: 'm1', createdAt: 1000));
    await cache.upsertMessage(
      _message(id: 'm1', createdAt: 1000),
    ); // realtime echo/dedup
    final msgs = await _allMessages(cache, 'c1');
    expect(msgs, hasLength(1));
    await db.close();
  });

  test('conversation upsert updates status in place', () async {
    final db = openChatDatabase(path: dbPath);
    final cache = ChatCache(db);
    await cache.upsertConversation(_conversation());
    await cache.upsertConversation(
      ConversationEntity(
        id: 'c1',
        companyId: 'group',
        customerId: 'cust-1',
        status: 'active',
        mode: 'staff',
        assignedTo: 'staff-9',
        lastMessageAt: 2000,
        createdAt: 1000,
        updatedAt: 2000,
      ),
    );
    final convs = await cache.conversations();
    expect(convs, hasLength(1));
    expect(convs.single.status, 'active');
    expect(convs.single.mode, 'staff');
    expect(convs.single.assignedTo, 'staff-9');
    await db.close();
  });

  test(
    'nullable columns round-trip (assignedTo null, timestamps null)',
    () async {
      final db = openChatDatabase(path: dbPath);
      final cache = ChatCache(db);
      await cache.upsertConversation(_conversation());
      final row = (await cache.conversations()).single;
      expect(row.assignedTo, isNull);
      expect(row.staffLastReadAt, isNull);
      await db.close();
    },
  );

  test('clear wipes both tables', () async {
    final db = openChatDatabase(path: dbPath);
    final cache = ChatCache(db);
    await cache.upsertConversation(_conversation());
    await cache.upsertMessage(_message());
    await cache.clear();
    expect(await cache.conversations(), isEmpty);
    expect(await _allMessages(cache, 'c1'), isEmpty);
    await db.close();
  });

  test('messages filter by conversation id (tenant of one thread)', () async {
    final db = openChatDatabase(path: dbPath);
    final cache = ChatCache(db);
    await cache.upsertMessage(_message(id: 'm1'));
    await cache.upsertMessage(
      const MessageEntity(
        id: 'm9',
        conversationId: 'c2',
        companyId: 'group',
        senderRole: 'staff',
        senderName: 'Support',
        body: 'hi',
        createdAt: 1001,
      ),
    );
    expect((await _allMessages(cache, 'c1')).single.id, 'm1');
    expect((await _allMessages(cache, 'c2')).single.id, 'm9');
    await db.close();
  });

  test(
    'server row with null clientMessageId stores null (AI messages)',
    () async {
      final db = openChatDatabase(path: dbPath);
      final cache = ChatCache(db);
      const ai = MessageEntity(
        id: 'ai-1',
        conversationId: 'c1',
        companyId: 'group',
        senderId: null,
        senderRole: 'ai',
        senderName: 'Adawy',
        body: 'أهلا',
        createdAt: 1000,
      );
      await cache.upsertMessage(ai);
      final row = (await _allMessages(cache, 'c1')).single;
      expect(row.clientMessageId, isNull);
      expect(row.senderId, isNull);
      await db.close();
    },
  );

  Future<bool> indexExists(ChatDatabase db) async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND "
          "name = 'chat_messages_conversation_created'",
        )
        .get();
    return rows.isNotEmpty;
  }

  test('G2: a fresh v2 database carries the thread-read index', () async {
    final db = openChatDatabase(path: dbPath);
    expect(await indexExists(db), isTrue);
    await db.close();
  });

  test(
    'G2 rewind: a v1 cache file (no index) upgrades to v2 — index created, rows survive',
    () async {
      // Simulate a REAL v1 device (chat schema born at v1): the table DDL is
      // IDENTICAL in v1 and v2 (the index is purely additive — no column was
      // added or dropped), so the rewind is: drop the index + rewind drift's
      // version marker (user_version pragma). The reopen then performs a true
      // v1 → v2 onUpgrade, not onCreate.
      final db1 = openChatDatabase(path: dbPath);
      final cache1 = ChatCache(db1);
      await cache1.upsertConversation(_conversation());
      await cache1.upsertMessage(_message(id: 'm1', createdAt: 1000));
      await cache1.upsertMessage(_message(id: 'm2', createdAt: 2000));
      await db1.customStatement(
        'DROP INDEX chat_messages_conversation_created',
      );
      await db1.customStatement('PRAGMA user_version = 1');
      expect(await indexExists(db1), isFalse);
      await db1.close();

      final db2 = openChatDatabase(path: dbPath);
      final cache2 = ChatCache(db2);
      // The upgrade ran (index back in sqlite_master) and the v1 rows
      // survived byte-identical.
      expect(await indexExists(db2), isTrue);
      final msgs = await _allMessages(cache2, 'c1');
      expect(msgs.map((m) => m.id).toList(), ['m1', 'm2']);
      // The indexed read path still answers correctly after the upgrade.
      final page = await cache2.messagesPage('c1');
      expect(page.map((m) => m.id).toList(), ['m1', 'm2']);
      await db2.close();
    },
  );
}
