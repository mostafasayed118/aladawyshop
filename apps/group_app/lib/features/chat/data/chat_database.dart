import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'chat_tables.dart';

part 'chat_database.g.dart';

@DriftDatabase(tables: [ChatConversations, ChatMessages])
class ChatDatabase extends _$ChatDatabase {
  ChatDatabase(super.executor);

  /// v1 = chat cache born (conversations + messages mirrors).
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(chatConversations);
      await m.createTable(chatMessages);
    },
    onUpgrade: (m, from, to) async {
      // v1 is the first schema — future versions add steps here.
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
