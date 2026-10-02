import 'package:realtime_client/realtime_client.dart';

/// Socket seam so the chat realtime wiring is testable without a live
/// realtime server. Production impl = the standalone `realtime_client`
/// package — deliberately NOT `supabase_flutter` (repo rule: the monorepo
/// carries no supabase_flutter anywhere).
abstract class ChatRealtimeSocket {
  /// Publishes the caller's JWT to the socket + all joined channels
  /// (realtime enforces the same RLS the REST API does).
  Future<void> setAuth(String? token);

  /// INSERT events on public.messages filtered to one conversation.
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  });

  /// UPDATE events on public.conversations filtered to one customer.
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  });

  /// INSERT + UPDATE events on public.conversations for the signed-in STAFF
  /// member — deliberately UNFILTERED: the customer_id eq-filter used for
  /// customers cannot express the staff predicate (queued OR assigned-to-me
  /// OR admin). Realtime enforces the same `conversations_read` RLS the
  /// REST API does, so an unfiltered subscription only ever delivers rows
  /// the member is allowed to see; the client re-filters with
  /// `staffQueueVisible` for rendering.
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  });

  Future<void> close();
}

abstract class ChatRealtimeSubscription {
  Future<void> cancel();
}

/// Production socket over `RealtimeClient` (realtime_client 2.13.0).
class SupabaseRealtimeSocket implements ChatRealtimeSocket {
  final RealtimeClient _client;
  final void Function(Object error)? onSubscriptionError;

  SupabaseRealtimeSocket({
    required String supabaseUrl,
    required String anonKey,
    this.onSubscriptionError,
  }) : _client = RealtimeClient(
         wssEndpoint(supabaseUrl),
         params: {'apikey': anonKey},
       ) {
    if (anonKey.isEmpty) {
      throw ArgumentError.value(anonKey, 'anonKey', 'must not be empty');
    }
  }

  /// `https://<ref>.supabase.co` -> `wss://<ref>.supabase.co/realtime/v1`
  static String wssEndpoint(String supabaseUrl) {
    final noSlash = supabaseUrl.endsWith('/')
        ? supabaseUrl.substring(0, supabaseUrl.length - 1)
        : supabaseUrl;
    return '${noSlash.replaceFirst('https://', 'wss://').replaceFirst('http://', 'ws://')}/realtime/v1';
  }

  ChatRealtimeSubscription _bind({
    required String topic,
    required PostgresChangeEvent event,
    required String table,
    required String column,
    required String value,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    final channel = _client.channel(topic, const RealtimeChannelConfig());
    channel.onPostgresChanges(
      event: event,
      schema: 'public',
      table: table,
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: column,
        value: value,
      ),
      callback: (payload) {
        try {
          onChange(Map<String, dynamic>.from(payload.newRecord));
        } catch (e) {
          onSubscriptionError?.call(e);
        }
      },
    );
    channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut) {
        onSubscriptionError?.call(
          error ?? StateError('realtime subscribe $status on $topic'),
        );
      }
    });
    return _ChannelSubscription(channel);
  }

  @override
  Future<void> setAuth(String? token) => _client.setAuth(token);

  @override
  ChatRealtimeSubscription subscribeMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _bind(
    topic: 'public:messages:$conversationId',
    event: PostgresChangeEvent.insert,
    table: 'messages',
    column: 'conversation_id',
    value: conversationId,
    onChange: onChange,
  );

  @override
  ChatRealtimeSubscription subscribeCustomerConversations({
    required String customerId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) => _bind(
    topic: 'public:conversations:$customerId',
    event: PostgresChangeEvent.update,
    table: 'conversations',
    column: 'customer_id',
    value: customerId,
    onChange: onChange,
  );

  @override
  ChatRealtimeSubscription subscribeStaffConversations({
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    // ONE channel carrying both event kinds — INSERT (a new queued thread)
    // and UPDATE (assign/close/mode flips). A single unsubscribe tears the
    // whole staff feed down.
    final channel = _client.channel(
      'public:conversations:staff',
      const RealtimeChannelConfig(),
    );
    for (final event in const [
      PostgresChangeEvent.insert,
      PostgresChangeEvent.update,
    ]) {
      channel.onPostgresChanges(
        event: event,
        schema: 'public',
        table: 'conversations',
        callback: (payload) {
          try {
            onChange(Map<String, dynamic>.from(payload.newRecord));
          } catch (e) {
            onSubscriptionError?.call(e);
          }
        },
      );
    }
    channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut) {
        onSubscriptionError?.call(
          error ?? StateError('realtime subscribe $status on staff feed'),
        );
      }
    });
    return _ChannelSubscription(channel);
  }

  @override
  Future<void> close() => _client.disconnect();
}

class _ChannelSubscription implements ChatRealtimeSubscription {
  final RealtimeChannel _channel;

  _ChannelSubscription(this._channel);

  @override
  Future<void> cancel() => _channel.unsubscribe();
}
