import 'package:realtime_client/realtime_client.dart';

/// Socket seam so the notifications realtime wiring is testable without a
/// live realtime server (same posture as the notifications layer's shop
/// mirror and group chat's ChatRealtimeSocket). Production impl = the
/// standalone `realtime_client` package — deliberately NOT
/// `supabase_flutter` (repo rule: the monorepo carries no supabase_flutter
/// anywhere).
///
/// A DEDICATED socket (NOTIF 2B-1 disclosure): the existing chat
/// `SupabaseRealtimeSocket`'s API admits no second-table subscription
/// without signature changes — `ChatRealtimeSocket` is the abstract seam the
/// frozen chat test fakes implement, and widening it would edit tests. So
/// the notifications feed rides its own RealtimeClient connection, exactly
/// the shop mirror's proven shape.
abstract class NotificationsRealtimeSocket {
  /// Publishes the caller's JWT to the socket + all joined channels
  /// (realtime enforces the same RLS the REST API does —
  /// notifications select where user_id = auth.uid()).
  Future<void> setAuth(String? token);

  /// INSERT + UPDATE events on public.notifications for ONE user — ONE
  /// channel carrying both kinds (mirror of the chat staff feed): INSERT =
  /// a new notification, UPDATE = a cross-device read receipt (read_at).
  ///
  /// FILTERING: RLS does the real filtering server-side (a signed-in socket
  /// only ever receives rows the owner may select); the `user_id eq` filter
  /// is the client-side confirmation the task brief requires — belt and
  /// braces, never the only gate.
  NotificationsRealtimeSubscription subscribeUserNotifications({
    required String userId,
    required void Function(Map<String, dynamic> newRow) onChange,
  });

  Future<void> close();
}

abstract class NotificationsRealtimeSubscription {
  Future<void> cancel();
}

/// Production socket over `RealtimeClient` (realtime_client 2.13.0).
class SupabaseNotificationsSocket implements NotificationsRealtimeSocket {
  final RealtimeClient _client;
  final void Function(Object error)? onSubscriptionError;

  SupabaseNotificationsSocket({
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

  @override
  Future<void> setAuth(String? token) => _client.setAuth(token);

  @override
  NotificationsRealtimeSubscription subscribeUserNotifications({
    required String userId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    final channel = _client.channel(
      'public:notifications:$userId',
      const RealtimeChannelConfig(),
    );
    for (final event in const [
      PostgresChangeEvent.insert,
      PostgresChangeEvent.update,
    ]) {
      channel.onPostgresChanges(
        event: event,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: userId,
        ),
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
          error ?? StateError('realtime subscribe $status on notifications'),
        );
      }
    });
    return _ChannelSubscription(channel);
  }

  @override
  Future<void> close() => _client.disconnect();
}

class _ChannelSubscription implements NotificationsRealtimeSubscription {
  final RealtimeChannel _channel;

  _ChannelSubscription(this._channel);

  @override
  Future<void> cancel() => _channel.unsubscribe();
}
