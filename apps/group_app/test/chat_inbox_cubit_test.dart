import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_service.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_socket.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';

ConversationEntity _conversation({String id = 'c1', int? lastMessageAt}) =>
    ConversationEntity(
      id: id,
      companyId: 'group',
      customerId: 'cust-1',
      status: 'queued',
      mode: 'ai',
      lastMessageAt: lastMessageAt,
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
    expect(cubit.state.conversations.map((c) => c.id).toList()..sort(), [
      'c1',
      'c2',
    ]);
    await cubit.close();
  });

  test('select: thread messages load oldest-first', () async {
    await cache.upsertConversation(_conversation());
    await cache.upsertMessage(_message(id: 'm2', createdAt: 2000));
    await cache.upsertMessage(_message(id: 'm1', createdAt: 1000));

    final cubit = ChatInboxCubit(cache);
    await cubit.select('c1');
    expect(cubit.state.selectedId, 'c1');
    expect(cubit.state.messagesLoading, isFalse);
    expect(cubit.state.messages.map((m) => m.id).toList(), ['m1', 'm2']);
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
    await cache.upsertMessage(_message(id: 'm9', conversationId: 'c2'));

    final cubit = ChatInboxCubit(cache);
    await cubit.select('c1');
    expect(cubit.state.messages.map((m) => m.id).toList(), ['m1']);
    await cubit.close();
  });

  test('load: cache failure → error state (never throws)', () async {
    final cubit = ChatInboxCubit(_FailingCache(db));
    await cubit.load();
    expect(cubit.state.status, ChatInboxStatus.failure);
    await cubit.close();
  });

  test(
    'load: cache failure → warning on the diagnostic channel (code only)',
    () async {
      // OBSERVE-SEED (audit 2026-10-04b #3): the catch now logs through the
      // single channel; the user-facing failure state is unchanged (the
      // test above still pins it). Sink is process-global: assign + restore.
      final captured = <AdawyLogEntry>[];
      AdawyLog.sink = _CaptureSink(captured);
      addTearDown(() => AdawyLog.sink = const DeveloperLogSink());

      final cubit = ChatInboxCubit(_FailingCache(db));
      await cubit.load();
      expect(cubit.state.status, ChatInboxStatus.failure);
      expect(captured.single.level, AdawyLogLevel.warning);
      expect(captured.single.context, 'group.chat_inbox_cubit');
      expect(captured.single.message, contains('code=chat.inbox_load_failed'));
      await cubit.close();
    },
  );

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

  test(
    'watchThread + fake feed: 1 delivered message → NO cache re-read',
    () async {
      await cache.upsertConversation(_conversation());
      final spy = _CountingCache(db, cache);
      final service = ChatRealtimeService(
        socket: _InboxFakeSocket(),
        cache: cache,
      );
      await service.startForCustomer(
        customerId: 'cust-1',
        accessToken: 'jwt-a',
      );

      final cubit = ChatInboxCubit(spy);
      await cubit.load();
      await cubit.select('c1');
      await cubit.watchThread(service);
      final convReadsBefore = spy.reads.conversationReads;
      expect(convReadsBefore, 1);
      final msgReadsBefore = spy.reads.messageReads;
      // Paged select: 1 page read + 1 has-more count.
      expect(msgReadsBefore, 2);

      // The realtime service fires ONE delivered message (the real feed is
      // the listen() source; here the fake socket proves the full wiring).
      (service.socket as _InboxFakeSocket).emit('messages:c1', {
        'id': 'm1',
        'conversation_id': 'c1',
        'company_id': 'group',
        'sender_role': 'staff',
        'sender_name': 'Support',
        'body': 'hello from staff',
        'created_at': 1500,
      });
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.messages.single.id, 'm1');
      expect(cubit.state.conversations.single.lastMessageAt, 1500);
      // THE PROOF: the handler did zero cache reads  no load() full re-read.
      expect(spy.reads.conversationReads, convReadsBefore);
      expect(spy.reads.messageReads, msgReadsBefore);
      await cubit.close();
      await service.dispose();
    },
  );

  test('onMessageDelivered: upsert keeps createdAt-ascending order', () async {
    await cache.upsertConversation(_conversation());
    await cache.upsertMessage(_message(id: 'm2', createdAt: 2000));
    final cubit = ChatInboxCubit(cache);
    await cubit.select('c1');
    expect(cubit.state.messages.single.id, 'm2');

    cubit.onMessageDelivered(_message(id: 'm1', createdAt: 1000));
    cubit.onMessageDelivered(_message(id: 'm3', createdAt: 3000));
    expect(cubit.state.messages.map((m) => m.id).toList(), ['m1', 'm2', 'm3']);
    await cubit.close();
  });

  test(
    'onMessageDelivered: same-id redelivery is an UPSERT, not a dupe',
    () async {
      await cache.upsertConversation(_conversation());
      await cache.upsertMessage(_message(id: 'm1', createdAt: 1000));
      final cubit = ChatInboxCubit(cache);
      await cubit.select('c1');

      cubit.onMessageDelivered(_message(id: 'm1', createdAt: 1000));
      expect(cubit.state.messages, hasLength(1));
      expect(cubit.state.messages.single.body, 'hello m1');
      await cubit.close();
    },
  );

  test('onMessageDelivered: lastMessageAt is advance-only', () async {
    await cache.upsertConversation(_conversation());
    final cubit = ChatInboxCubit(cache);
    await cubit.load();

    cubit.onMessageDelivered(_message(id: 'm1', createdAt: 5000));
    expect(cubit.state.conversations.single.lastMessageAt, 5000);
    // An older/stale row never regresses the stamp.
    cubit.onMessageDelivered(_message(id: 'm0', createdAt: 2000));
    expect(cubit.state.conversations.single.lastMessageAt, 5000);
    await cubit.close();
  });

  test(
    'onMessageDelivered: delivered conversation re-sorts to the top',
    () async {
      await cache.upsertConversation(
        _conversation(id: 'c1', lastMessageAt: 1000),
      );
      await cache.upsertConversation(
        _conversation(id: 'c2', lastMessageAt: 2000),
      );
      final cubit = ChatInboxCubit(cache);
      await cubit.load();
      expect(cubit.state.conversations.map((c) => c.id), ['c2', 'c1']);

      cubit.onMessageDelivered(
        _message(id: 'm9', conversationId: 'c1', createdAt: 3000),
      );

      expect(cubit.state.conversations.map((c) => c.id), ['c1', 'c2']);
      expect(cubit.state.conversations.first.lastMessageAt, 3000);
      await cubit.close();
    },
  );
}

class _CacheReads {
  int conversationReads = 0;
  int messageReads = 0;
}

/// Counts conversations()/messagesPage() reads while delegating to the real
/// cache  the spy behind the "1 message → no load call" proof.
class _CountingCache extends ChatCache {
  final ChatCache _inner;
  final reads = _CacheReads();

  _CountingCache(super.db, this._inner);

  @override
  Future<List<ChatConversation>> conversations() {
    reads.conversationReads++;
    return _inner.conversations();
  }

  @override
  Future<List<ChatMessage>> messagesPage(
    String conversationId, {
    int limit = ChatCache.messagePageSize,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) {
    reads.messageReads++;
    return _inner.messagesPage(
      conversationId,
      limit: limit,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }

  @override
  Future<int> messageCount(
    String conversationId, {
    int? beforeCreatedAtMs,
    String? beforeId,
  }) {
    reads.messageReads++;
    return _inner.messageCount(
      conversationId,
      beforeCreatedAtMs: beforeCreatedAtMs,
      beforeId: beforeId,
    );
  }
}

/// Minimal fake socket for the end-to-end handler wiring test.
class _InboxFakeSocket implements ChatRealtimeSocket {
  final Map<String, void Function(Map<String, dynamic>)> callbacks = {};

  @override
  Future<void> setAuth(String? token) async {}

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    callbacks['messages:$conversationId'] = onChange;
    return _NoopSub();
  }

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    callbacks['conversations:$customerId'] = onChange;
    return _NoopSub();
  }

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    callbacks['conversations:staff'] = onChange;
    return _NoopSub();
  }

  @override
  Future<void> close() async {}

  void emit(String key, Map<String, dynamic> row) => callbacks[key]!(row);
}

class _NoopSub implements ChatRealtimeSubscription {
  @override
  Future<void> cancel() async {}
}

/// Deterministic cache failure: a closed in-memory database answers selects
/// without throwing, so the error path needs an explicit throwing fake.
class _FailingCache extends ChatCache {
  _FailingCache(super.db);

  @override
  Future<List<ChatConversation>> conversations() => throw Exception('boom');
}

class _CaptureSink implements AdawyLogSink {
  final List<AdawyLogEntry> entries;
  _CaptureSink(this.entries);

  @override
  void emit(AdawyLogEntry entry) => entries.add(entry);
}
