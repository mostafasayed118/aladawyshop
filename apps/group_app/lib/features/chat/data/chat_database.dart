import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'chat_tables.dart';

part 'chat_database.g.dart';

@DriftDatabase(tables: [ChatConversations, ChatMessages])
class ChatDatabase extends _$ChatDatabase {
  ChatDatabase(super.executor);

  /// v1 = chat cache born (conversations + messages mirrors).
  /// v2 = G2 additive drift index on chat_messages (conversationId,
  /// createdAt) — thread reads no longer scan/sort the whole mirror.
  /// No column was added or dropped, so a v1 file upgrades with zero
  /// rewrites (the rewind test in chat_db_test.dart proves it).
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(chatConversations);
      await m.createTable(chatMessages);
      // drift's createTable does NOT create @TableIndex indexes (verified
      // against drift 2.35.1 + the fresh-v2 test) — create it explicitly.
      await m.createIndex(chatMessagesConversationCreated);
    },
    onUpgrade: (m, from, to) async {
      // v2 (G2): the thread-read index. Purely additive — the table DDL is
      // identical to v1, so only the index needs creating.
      if (from < 2) {
        await m.createIndex(chatMessagesConversationCreated);
      }
    },
  );
}

/// File-backed handle — the cache must SURVIVE restarts to be worth anything
/// (AGENTS restart-test lesson: a memory DB dies with the connection and
/// proves nothing). systemTemp keeps it deterministic for tests and marks the
/// data as disposable cache (the server is the source of truth).
ChatDatabase openChatDatabase({String? path}) {
  final file = File(
    path ?? '${Directory.systemTemp.path}/group_chat_cache_v1.sqlite',
  );
  return ChatDatabase(LazyDatabase(() async => NativeDatabase(file)));
}
