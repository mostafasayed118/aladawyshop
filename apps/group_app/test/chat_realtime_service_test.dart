import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/chat/data/chat_models.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_service.dart';
import 'package:group_app/features/chat/data/realtime/chat_realtime_socket.dart';

class FakeSubscription implements ChatRealtimeSubscription {
  bool cancelled = false;
  final String label;

  FakeSubscription(this.label);

  @override
  Future<void> cancel() async => cancelled = true;
}

class FakeSocket implements ChatRealtimeSocket {
  final List<String?> authTokens = [];
  final List<String> subscribedTopics = [];
  final List<FakeSubscription> subscriptions = [];

  /// Test fires these to simulate server events.
  final Map<String, void Function(Map<String, dynamic>)> callbacks = {};

  @override
  Future<void> setAuth(String? token) async => authTokens.add(token);

  ChatRealtimeSubscription _bind(
    String topic,
    String key,
    void Function(Map<String, dynamic>) onChange,
  ) {
    subscribedTopics.add(topic);
    callbacks[key] = onChange;
    final sub = FakeSubscription(topic);
    subscriptions.add(sub);
    return sub;
  }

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

ChatDatabase _memoryDb() => ChatDatabase(NativeDatabase.memory());

void main() {
  late FakeSocket socket;
  late ChatDatabase db;
  late ChatRealtimeService service;

  setUp(() {
    socket = FakeSocket();
    db = _memoryDb();
    service = ChatRealtimeService(socket: socket, cache: ChatCache(db));
  });

  tearDown(() => db.close());

  test(
    'startForCustomer pushes the token + subscribes the conversation feed',
    () async {
      await service.startForCustomer(
        customerId: 'cust-1',
        accessToken: 'jwt-a',
      );
      expect(socket.authTokens, ['jwt-a']);
      expect(socket.subscribedTopics, ['conversations:cust-1']);
    },
  );

  test('conversation event → cache row + stream emission', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    final received = <ConversationEntity>[];
    final sub = service.conversationUpdates.listen(received.add);

    socket.emit('conversations:cust-1', {
      'id': 'c1',
      'company_id': 'group',
      'customer_id': 'cust-1',
      'status': 'queued',
      'mode': 'ai',
      'created_at': 1000,
      'updated_at': 1000,
    });
    await Future<void>.delayed(Duration.zero);

    final convs = await service.cache.conversations();
    expect(convs, hasLength(1));
    expect(convs.single.status, 'queued');
    expect(received.single.id, 'c1');
    await sub.cancel();
  });

  test('watchConversation → message event lands in cache + stream', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    await service.watchConversation('c1');
    expect(socket.subscribedTopics, contains('messages:c1'));

    final received = <MessageEntity>[];
    final sub = service.messageUpdates.listen(received.add);

    socket.emit('messages:c1', {
      'id': 'm1',
      'conversation_id': 'c1',
      'company_id': 'group',
      'sender_role': 'customer',
      'sender_name': 'Mustafa',
      'body': 'hello',
      'created_at': 1000,
    });
    await Future<void>.delayed(Duration.zero);

    final msgs = await service.cache.messagesPage('c1', limit: 1000);
    expect(msgs.single.body, 'hello');
    expect(received.single.id, 'm1');
    await sub.cancel();
  });

  test('watchConversation is idempotent per conversation', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    await service.watchConversation('c1');
    await service.watchConversation('c1');
    expect(
      socket.subscribedTopics.where((t) => t == 'messages:c1'),
      hasLength(1),
    );
  });

  test(
    'watchConversation before startForCustomer throws (no authed socket)',
    () async {
      expect(() => service.watchConversation('c1'), throwsStateError);
    },
  );

  test('unwatchConversation cancels only that subscription', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    final s1 = await _watch(service, socket, 'c1');
    final s2 = await _watch(service, socket, 'c2');
    await service.unwatchConversation('c1');
    expect(s1.cancelled, isTrue);
    expect(s2.cancelled, isFalse);
  });

  test('stop cancels everything + unauths the socket', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    final convSub = socket.subscriptions.single;
    await service.watchConversation('c1');
    final msgSub = socket.subscriptions.last;

    await service.stop();
    expect(convSub.cancelled, isTrue);
    expect(msgSub.cancelled, isTrue);
    expect(socket.authTokens.last, isNull);
    expect(socket.subscribedTopics, hasLength(2));
  });

  test('startForCustomer re-call with the SAME customer is a no-op', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-b');
    expect(
      socket.subscribedTopics.where((t) => t.startsWith('conversations:')),
      hasLength(1),
    );
    // The fresh token still reached the socket.
    expect(socket.authTokens, ['jwt-a', 'jwt-b']);
  });

  test('startForCustomer for a DIFFERENT customer re-subscribes', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    final old = socket.subscriptions.single;
    await service.startForCustomer(customerId: 'cust-2', accessToken: 'jwt-b');
    expect(old.cancelled, isTrue);
    expect(
      socket.subscribedTopics.where((t) => t.startsWith('conversations:')),
      ['conversations:cust-1', 'conversations:cust-2'],
    );
  });

  test('dispose closes the broadcast streams (terminal teardown)', () async {
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    await service.watchConversation('c1');
    final convSub = socket.subscriptions.first;
    final msgSub = socket.subscriptions.last;

    await service.dispose();
    expect(convSub.cancelled, isTrue);
    expect(msgSub.cancelled, isTrue);
    expect(socket.authTokens.last, isNull); // stop() ran inside dispose
    // Both broadcast controllers are closed — a late listener gets onDone.
    final messagesDone = Completer<void>();
    service.messageUpdates.listen((_) {}, onDone: messagesDone.complete);
    await messagesDone.future;
    final conversationsDone = Completer<void>();
    service.conversationUpdates.listen(
      (_) {},
      onDone: conversationsDone.complete,
    );
    await conversationsDone.future;
    // A late event after dispose is a no-op (isClosed guards), never throws.
    socket.emit('messages:c1', {
      'id': 'm1',
      'conversation_id': 'c1',
      'company_id': 'group',
      'sender_role': 'customer',
      'sender_name': 'Mustafa',
      'body': 'hello',
      'created_at': 1000,
    });
    await Future<void>.delayed(Duration.zero);
    // Double dispose is safe.
    await service.dispose();
  });

  test('a cache write failure never kills the realtime stream', () async {
    // Slam the db shut behind the service's back — the emit must not throw.
    await db.close();
    await service.startForCustomer(customerId: 'cust-1', accessToken: 'jwt-a');
    final received = <ConversationEntity>[];
    final sub = service.conversationUpdates.listen(received.add);
    socket.emit('conversations:cust-1', {
      'id': 'c1',
      'customer_id': 'cust-1',
      'created_at': 1000,
      'updated_at': 1000,
    });
    await Future<void>.delayed(Duration.zero);
    expect(received.single.id, 'c1');
    await sub.cancel();
  });

  test('startForStaff pushes the token + subscribes the staff feed', () async {
    await service.startForStaff(accessToken: 'staff-jwt');
    expect(socket.authTokens, ['staff-jwt']);
    expect(socket.subscribedTopics, ['conversations:staff']);
  });

  test('startForStaff is idempotent (repeated readiness emissions)', () async {
    await service.startForStaff(accessToken: 'staff-jwt');
    await service.startForStaff(accessToken: 'staff-jwt-2');
    expect(
      socket.subscribedTopics.where((t) => t == 'conversations:staff'),
      hasLength(1),
    );
    // The fresh token still reached the socket.
    expect(socket.authTokens, ['staff-jwt', 'staff-jwt-2']);
  });

  test('staff conversation event → cache row + stream emission', () async {
    await service.startForStaff(accessToken: 'staff-jwt');
    final received = <ConversationEntity>[];
    final sub = service.conversationUpdates.listen(received.add);

    socket.emit('conversations:staff', {
      'id': 'c9',
      'company_id': 'group',
      'customer_id': 'cust-7',
      'status': 'queued',
      'mode': 'ai',
      'created_at': 2000,
      'updated_at': 2000,
    });
    await Future<void>.delayed(Duration.zero);

    final convs = await service.cache.conversations();
    expect(convs.single.id, 'c9');
    expect(received.single.customerId, 'cust-7');
    await sub.cancel();
  });

  test('staff + customer feeds coexist; stop tears BOTH down', () async {
    await service.startForCustomer(
      customerId: 'cust-1',
      accessToken: 'jwt-a',
    );
    await service.startForStaff(accessToken: 'jwt-a');
    expect(socket.subscribedTopics, [
      'conversations:cust-1',
      'conversations:staff',
    ]);

    await service.stop();
    expect(
      socket.subscriptions.every((s) => s.cancelled),
      isTrue,
      reason: 'customer, staff and every message sub must all be cancelled',
    );
    expect(socket.authTokens.last, isNull);
    // Restart-safe: the staff feed can start again after a stop.
    await service.startForStaff(accessToken: 'jwt-b');
    expect(
      socket.subscribedTopics.where((t) => t == 'conversations:staff'),
      hasLength(2),
    );
  });
}

/// watchConversation returns void — grab the fake's subscription record via
/// the ordered subscriptions list (index n = the n-th subscribe call).
Future<FakeSubscription> _watch(
  ChatRealtimeService service,
  FakeSocket socket,
  String conversationId,
) async {
  final before = socket.subscriptions.length;
  await service.watchConversation(conversationId);
  return socket.subscriptions[before];
}
