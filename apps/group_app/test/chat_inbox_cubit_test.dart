import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';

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
  String conversationId = 'c1',
  int createdAt = 1000,
}) => MessageEntity(
  id: id,
  conversationId: conversationId,
  companyId: 'group',
  senderId: 'cust-1',
  senderRole: 'customer',
  senderName: 'Mustafa',
  body: 'hello $id',
  createdAt: createdAt,
);

void main() {
  late ChatDatabase db;
  late ChatCache cache;

  setUp(() {
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
  });

  tearDown(() => db.close());

  test('load: empty cache → ready with no conversations', () async {
    final cubit = ChatInboxCubit(cache);
    await cubit.load();
    expect(cubit.state.status, ChatInboxStatus.ready);
    expect(cubit.state.conversations, isEmpty);
    await cubit.close();
  });

  test('load: cached conversations surface in state', () async {
    await cache.upsertConversation(_conversation(id: 'c1'));
    await cache.upsertConversation(_conversation(id: 'c2'));

    final cubit = ChatInboxCubit(cache);
    await cubit.load();
    expect(cubit.state.status, ChatInboxStatus.ready);
    expect(
      cubit.state.conversations.map((c) => c.id).toList()..sort(),
      ['c1', 'c2'],
    );
    await cubit.close();
  });

  test('select: thread messages load oldest-first', () async {
    await cache.upsertConversation(_conversation());
    await cache.upsertMessage(
      _message(id: 'm2', createdAt: 2000),
    );
    await cache.upsertMessage(
      _message(id: 'm1', createdAt: 1000),
    );

    final cubit = ChatInboxCubit(cache);
    await cubit.select('c1');
    expect(cubit.state.selectedId, 'c1');
    expect(cubit.state.messagesLoading, isFalse);
    expect(
      cubit.state.messages.map((m) => m.id).toList(),
      ['m1', 'm2'],
    );
    await cubit.close();
  });

  test('select: unknown thread → empty messages, no crash', () async {
    final cubit = ChatInboxCubit(cache);
    await cubit.select('nope');
    expect(cubit.state.selectedId, 'nope');
    expect(cubit.state.messages, isEmpty);
    expect(cubit.state.messagesLoading, isFalse);
    await cubit.close();
  });

  test('select: only the open thread’s messages surface', () async {
    await cache.upsertMessage(_message(id: 'm1', conversationId: 'c1'));
    await cache.upsertMessage(
      _message(id: 'm9', conversationId: 'c2'),
    );

    final cubit = ChatInboxCubit(cache);
    await cubit.select('c1');
    expect(
      cubit.state.messages.map((m) => m.id).toList(),
      ['m1'],
    );
    await cubit.close();
  });

  test('load: cache failure → error state (never throws)', () async {
    final cubit = ChatInboxCubit(_FailingCache(db));
    await cubit.load();
    expect(cubit.state.status, ChatInboxStatus.error);
    await cubit.close();
  });

  test('refresh: re-reads the list and the open thread', () async {
    await cache.upsertConversation(_conversation());
    final cubit = ChatInboxCubit(cache);
    await cubit.load();
    await cubit.select('c1');
    expect(cubit.state.messages, isEmpty);

    await cache.upsertMessage(_message());
    await cubit.refresh();
    expect(cubit.state.status, ChatInboxStatus.ready);
    expect(cubit.state.messages.single.id, 'm1');
    await cubit.close();
  });
}

/// Deterministic cache failure: a closed in-memory database answers selects
/// without throwing, so the error path needs an explicit throwing fake.
class _FailingCache extends ChatCache {
  _FailingCache(super.db);

  @override
  Future<List<ChatConversation>> conversations() =>
      throw Exception('boom');
}
