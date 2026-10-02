import 'dart:async';

import '../chat_models.dart';
import '../chat_cache.dart';
import 'chat_realtime_socket.dart';

/// App-local chat realtime service (G4a scope 2): subscribes postgres_changes
/// on messages (filter conversation_id) and conversations (filter
/// customer_id) using the user's access token, and mirrors every received row
/// into the local Drift cache while re-emitting it on a stream for the UI.
/// STAFF (G4c): [startForStaff] subscribes the conversations INSERT+UPDATE
/// feed unfiltered — realtime enforces the `conversations_read` RLS
/// predicate (queued OR assigned-to-me OR admin), so only visible rows
/// arrive; the UI re-filters with `staffQueueVisible`. Customer and staff
/// subscriptions may coexist on one session (a staff member is also a
/// customer); [stop] tears both down.
class ChatRealtimeService {
  final ChatRealtimeSocket socket;
  final ChatCache cache;

  final _messagesController = StreamController<MessageEntity>.broadcast();
  final _conversationsController =
      StreamController<ConversationEntity>.broadcast();

  /// New/updated message rows for every watched conversation.
  Stream<MessageEntity> get messageUpdates => _messagesController.stream;

  /// Status/mode updates for the signed-in customer's conversations.
  Stream<ConversationEntity> get conversationUpdates =>
      _conversationsController.stream;

  ChatRealtimeSubscription? _conversationSub;
  ChatRealtimeSubscription? _staffSub;
  final Map<String, ChatRealtimeSubscription> _messageSubs = {};
  String? _customerId;
  bool _authed = false;

  ChatRealtimeService({required this.socket, required this.cache});

  /// Signs the socket in and subscribes the customer's conversation feed.
  /// Idempotent per customer.
  Future<void> startForCustomer({
    required String customerId,
    required String accessToken,
  }) async {
    await socket.setAuth(accessToken);
    _authed = true;
    if (_conversationSub != null && _customerId == customerId) return;
    await _conversationSub?.cancel();
    _customerId = customerId;
    _conversationSub = socket.subscribeCustomerConversations(
      customerId: customerId,
      onChange: (row) => _onConversation(ConversationEntity.fromJson(row)),
    );
  }

  /// Signs the socket in and subscribes the STAFF conversation feed
  /// (INSERT + UPDATE, RLS-scoped server-side — see
  /// [ChatRealtimeSocket.subscribeStaffConversations]). Idempotent: the
  /// staff directory cubit may report readiness more than once per session.
  /// Coexists with [startForCustomer] — the message/conversation handlers
  /// and [stop] are shared.
  Future<void> startForStaff({required String accessToken}) async {
    await socket.setAuth(accessToken);
    _authed = true;
    if (_staffSub != null) return;
    _staffSub = socket.subscribeStaffConversations(
      onChange: (row) => _onConversation(ConversationEntity.fromJson(row)),
    );
  }

  /// Live message feed for one open conversation (the inbox task's entry
  /// point — wired now, consumed in G4c).
  Future<void> watchConversation(String conversationId) async {
    if (!_authed) {
      throw StateError('startForCustomer must run before watchConversation');
    }
    if (_messageSubs.containsKey(conversationId)) return;
    _messageSubs[conversationId] = socket.subscribeMessages(
      conversationId: conversationId,
      onChange: (row) => _onMessage(MessageEntity.fromJson(row)),
    );
  }

  Future<void> unwatchConversation(String conversationId) async {
    final sub = _messageSubs.remove(conversationId);
    await sub?.cancel();
  }

  /// Sign-out / teardown: drop all subscriptions + unauth the socket.
  /// Restart-safe: the streams stay open so the service can start again.
  Future<void> stop() async {
    for (final sub in _messageSubs.values) {
      await sub.cancel();
    }
    _messageSubs.clear();
    await _conversationSub?.cancel();
    _conversationSub = null;
    await _staffSub?.cancel();
    _staffSub = null;
    _customerId = null;
    _authed = false;
    await socket.setAuth(null);
  }

  bool _disposed = false;

  /// TERMINAL teardown: [stop] + close both broadcast controllers. After
  /// this the service is dead for good (listening to either stream throws)
  /// — later events are no-ops (the isClosed guards in the handlers).
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    await _messagesController.close();
    await _conversationsController.close();
  }

  void _onConversation(ConversationEntity e) {
    _cacheWrite(() => cache.upsertConversation(e));
    if (!_conversationsController.isClosed) {
      _conversationsController.add(e);
    }
  }

  void _onMessage(MessageEntity e) {
    _cacheWrite(() => cache.upsertMessage(e));
    if (!_messagesController.isClosed) {
      _messagesController.add(e);
    }
  }

  /// A cache failure must never take down the realtime stream.
  void _cacheWrite(Future<void> Function() write) {
    write().catchError((_) {});
  }
}
