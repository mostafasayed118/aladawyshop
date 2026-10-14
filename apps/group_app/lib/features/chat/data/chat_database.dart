import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'chat_tables.dart';

part 'chat_database.g.dart';

@DriftDatabase(tables: [ChatConversations, ChatMessages, ChatNotifications])
class ChatDatabase extends _$ChatDatabase {
  ChatDatabase(super.executor);

  /// v1 = chat cache born (conversations + messages mirrors).
  /// v2 = G2 additive drift index on chat_messages (conversationId,
  ///      createdAt)  thread reads no longer scan/sort the whole mirror.
  ///      No column was added or dropped, so a v1 file upgrades with zero
  ///      rewrites (the rewind test in chat_db_test.dart proves it).
  /// v3 = NOTIF 2B-1 additive `chat_notifications` cache table (mirror of
  ///      public.notifications) + its (user_id, created_at) index  pure
  ///      addition, no rewrites (the shop AppDatabase v14 arm's shape).
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(chatConversations);
      await m.createTable(chatMessages);
      // drift's createTable does NOT create @TableIndex indexes (verified
      // against drift 2.35.1 + the fresh-v2 test)  create it explicitly.
      await m.createIndex(chatMessagesConversationCreated);
      // NOTIF 2B-1 (v3): the notifications cache mirror + its index (same
      // createTable gap as every @TableIndex above).
      await m.createTable(chatNotifications);
      await m.createIndex(chatNotificationsUserCreatedIdx);
    },
    onUpgrade: (m, from, to) async {
      // v2 (G2): the thread-read index. Purely additive  the table DDL is
      // identical to v1, so only the index needs creating.
      if (from < 2) {
        await m.createIndex(chatMessagesConversationCreated);
      }
      // v3 (NOTIF 2B-1): the notifications cache table  pure addition
      // (the shop cartDraft-at-v5 shape); every pre-existing row survives
      // byte-identical. The user+created index rides along (same
      // createTable gap as onCreate)  GUARDED: a file that already carries
      // the index (rewind-simulated upgrades  the frozen chat_db_test
      // rewind drops only the v2 index) would die on a duplicate CREATE
      // INDEX (the shop AppDatabase v11/v13 _createIndexIfAbsent shape).
      if (from < 3) {
        await m.createTable(chatNotifications);
        await _createIndexIfAbsent(m, chatNotificationsUserCreatedIdx);
      }
    },
  );

  /// drift 2.35.1 offers no create-if-absent API  `Migrator.createIndex`
  /// executes the Index's stored SQL verbatim (plain `CREATE INDEX`), so a
  /// guarded creation probes sqlite_master first (the same authority
  /// SQLite's `CREATE INDEX IF NOT EXISTS` reads).
  Future<void> _createIndexIfAbsent(Migrator m, Index index) async {
    final existing = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'index' AND name = ?",
      variables: [Variable.withString(index.entityName)],
    ).get();
    if (existing.isEmpty) {
      await m.createIndex(index);
    }
  }
}

/// File-backed handle  the cache must SURVIVE restarts to be worth anything
/// (AGENTS restart-test lesson: a memory DB dies with the connection and
/// proves nothing). systemTemp keeps it deterministic for tests and marks the
/// data as disposable cache (the server is the source of truth).
ChatDatabase openChatDatabase({String? path}) {
  final file = File(
    path ?? '${Directory.systemTemp.path}/group_chat_cache_v1.sqlite',
  );
  // FIX-2 T-C: DB work on a background isolate (drift's documented
  // drop-in; the shop AppDatabase does the same)  main-isolate jank from
  // cache reads stays off the UI thread.
  return ChatDatabase(
    LazyDatabase(() async => NativeDatabase.createInBackground(file)),
  );
}
