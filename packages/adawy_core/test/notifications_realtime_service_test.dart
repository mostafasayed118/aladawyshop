import 'package:adawy_core/src/notifications/notifications_cache_sink.dart';
import 'package:adawy_core/src/notifications/notifications_models.dart';
import 'package:adawy_core/src/notifications/notifications_realtime_service.dart';
import 'package:adawy_core/src/notifications/notifications_realtime_socket.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingSocket implements NotificationsRealtimeSocket {
  final List<String?> authTokens = [];
  final List<String> subscribedUsers = [];
  int closes = 0;

  @override
  Future<void> setAuth(String? token) async => authTokens.add(token);

  @override
  NotificationsRealtimeSubscription subscribeUserNotifications({
    required String userId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    subscribedUsers.add(userId);
    return _RecordingSubscription();
  }

  @override
  Future<void> close() async => closes++;
}

class _RecordingSubscription implements NotificationsRealtimeSubscription {
  int cancels = 0;

  @override
  Future<void> cancel() async => cancels++;
}

class _RecordingCache implements NotificationsCacheSink {
  @override
  Future<void> upsert(NotificationEntity e) async {}
}

void main() {
  late _RecordingSocket socket;
  late NotificationsRealtimeService service;

  setUp(() {
    socket = _RecordingSocket();
    service = NotificationsRealtimeService(
      socket: socket,
      cache: _RecordingCache(),
    );
  });

  group('resubscribe (N-AUD-2)', () {
    test(
      're-runs setAuth + subscribe with the SAME uid (retained token)',
      () async {
        await service.start(userId: 'u1', accessToken: 't1');
        final firstSub = socket.subscribedUsers.length;

        await service.resubscribe();

        // stop() cancels + unauths, start() re-auths + re-subscribes.
        expect(socket.authTokens, ['t1', null, 't1']);
        expect(socket.subscribedUsers, ['u1', 'u1']);
        expect(socket.subscribedUsers.length, firstSub + 1);
      },
    );

    test('a FRESH accessToken rides the re-subscribe and is retained', () async {
      await service.start(userId: 'u1', accessToken: 't1');

      await service.resubscribe(accessToken: 't2');
      expect(socket.authTokens, ['t1', null, 't2']);

      // The fresh token is now the retained one: a bare resubscribe reuses it.
      await service.resubscribe();
      expect(socket.authTokens, ['t1', null, 't2', null, 't2']);
    });

    test(
      'before any start: a no-op (nothing subscribed, nothing authed)',
      () async {
        await service.resubscribe();
        expect(socket.authTokens, isEmpty);
        expect(socket.subscribedUsers, isEmpty);
      },
    );

    test('after dispose: a terminal no-op', () async {
      await service.start(userId: 'u1', accessToken: 't1');
      await service.dispose();
      final tokensAtDispose = socket.authTokens.length;

      await service.resubscribe(accessToken: 't2');

      expect(socket.authTokens.length, tokensAtDispose);
      expect(socket.subscribedUsers, ['u1']);
    });
  });

  group('socket lifecycle', () {
    test('stop stays WARM: no socket close (restart-safe contract)', () async {
      await service.start(userId: 'u1', accessToken: 't1');
      await service.stop();
      expect(socket.closes, 0);
      expect(socket.authTokens, ['t1', null]);
    });

    test('dispose closes the socket exactly once (idempotent)', () async {
      await service.start(userId: 'u1', accessToken: 't1');

      await service.dispose();
      expect(socket.closes, 1);

      await service.dispose();
      expect(socket.closes, 1, reason: 'second dispose is a no-op');
    });
  });
}
