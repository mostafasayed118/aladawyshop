import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_service.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_socket.dart';
import 'package:group_app/features/chat/presentation/cubit/chat_inbox_cubit.dart';

/// Fake-socket pattern (mirrors chat_realtime_service_test.dart): the test
/// fires server events through [emit] to simulate the realtime feed.
class FakeSubscription implements ChatRealtimeSubscription {
  bool cancelled = false;

  @override
  Future<void> cancel() async => cancelled = true;
}

class FakeSocket implements ChatRealtimeSocket {
  final List<String> subscribedTopics = [];
  final List<FakeSubscription> subscriptions = [];
  final Map<String, void Function(Map<String, dynamic>)> callbacks = {};

  ChatRealtimeSubscription _bind(
    String topic,
    String key,
    void Function(Map<String, dynamic>) onChange,
  ) {
    subscribedTopics.add(topic);
    callbacks[key] = onChange;
    final sub = FakeSubscription();
    subscriptions.add(sub);
    return sub;
  }

  @override
  Future<void> setAuth(String? token) async {}

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _bind('messages:$conversationId', 'messages:$conversationId', onChange);

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) =>
      _bind('conversations:$customerId', 'conversations:$customerId', onChange);

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _bind('conversations:staff', 'conversations:staff', onChange);

  @override
  Future<void> close() async {}

  void emit(String key, Map<String, dynamic> row) => callbacks[key]!(row);
}

Map<String, dynamic> _messageRow({
  String id = 'm1',
  String conversationId = 'c1',
  int createdAt = 1000,
}) => {
  'id': id,
  'conversation_id': conversationId,
  'company_id': 'group',
  'sender_role': 'customer',
  'sender_name': 'Mustafa',
  'body': 'hello $id',
  'created_at': createdAt,
};

ConversationEntity _conversation({String id = 'c1'}) => ConversationEntity(
  id: id,
  companyId: 'group',
  customerId: 'cust-1',
  status: 'queued',
  mode: 'ai',
  createdAt: 1000,
  updatedAt: 1000,
);

void main() {
  late FakeSocket socket;
  late ChatDatabase db;
  late ChatCache cache;
  late ChatRealtimeService service;

  setUp(() {
    socket = FakeSocket();
    db = ChatDatabase(NativeDatabase.memory());
    cache = ChatCache(db);
    service = ChatRealtimeService(socket: socket, cache: cache);
  });

  tearDown(() => db.close());

  Future<ChatInboxCubit> openThread(String id) async {
    await cache.upsertConversation(_conversation(id: id));
    final cubit = ChatInboxCubit(cache);
    await cubit.select(id);
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    return cubit;
  }

  test('watchThread subscribes the open conversation’s feed', () async {
    final cubit = await openThread('c1');
    await cubit.watchThread(service);
    expect(socket.subscribedTopics, contains('messages:c1'));
    await cubit.close();
  });

  test('watchThread with no selected thread is a no-op', () async {
    final cubit = ChatInboxCubit(cache);
    await cubit.watchThread(service);
    expect(socket.subscribedTopics, isEmpty);
    await cubit.close();
  });

  test(
    'live message event lands in the open thread (no manual refresh)',
    () async {
      final cubit = await openThread('c1');
      await cubit.watchThread(service);
      expect(cubit.state.messages, isEmpty);

      socket.emit('messages:c1', _messageRow(id: 'm1'));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(cubit.state.messages.map((m) => m.id).toList(), ['m1']);
      await cubit.close();
    },
  );

  test('events for OTHER threads do not touch the open thread', () async {
    final cubit = await openThread('c1');
    await cubit.watchThread(service);
    // A second watcher (e.g. another open thread elsewhere) feeds c2 events
    // into the shared messageUpdates stream — this cubit's filter drops them.
    await service.watchConversation('c2');

    socket.emit('messages:c2', _messageRow(id: 'm9', conversationId: 'c2'));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(cubit.state.messages, isEmpty);
    await cubit.close();
  });

  test('watchThread is idempotent per thread (one subscription)', () async {
    final cubit = await openThread('c1');
    await cubit.watchThread(service);
    await cubit.watchThread(service);
    expect(
      socket.subscribedTopics.where((t) => t == 'messages:c1'),
      hasLength(1),
    );
    await cubit.close();
  });

  test(
    'unwatchThread cancels the subscription; later events ignored',
    () async {
      final cubit = await openThread('c1');
      await cubit.watchThread(service);
      // subscriptions[0] is the customer conversation feed; last is this
      // thread's message feed.
      final sub = socket.subscriptions.last;

      await cubit.unwatchThread();
      expect(sub.cancelled, isTrue);

      socket.emit('messages:c1', _messageRow(id: 'm1'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(cubit.state.messages, isEmpty);
      await cubit.close();
    },
  );

  test('close detaches the live feed', () async {
    final cubit = await openThread('c1');
    await cubit.watchThread(service);
    final sub = socket.subscriptions.last;

    await cubit.close();
    expect(sub.cancelled, isTrue);
  });
}
