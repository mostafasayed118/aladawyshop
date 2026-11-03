import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart'
    show AuthorizationStatus;
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/notifications/data/fcm_registration_service.dart';
import 'package:shop_app/features/notifications/data/fcm_token_transport.dart';

/// N-FIX-TAIL: the plain start() path now RECORDS the token it registered
/// (the refresh path always did)  so stop() can unregister the
/// initially-registered device on sign-out instead of leaking an orphan
/// row. Guard semantics pinned: a FAILED register records nothing, so
/// stop() never unregisters a token the server never saw. Step seams only
/// (fcm_registration_service_test.dart's shape)  no Firebase channel is
/// ever constructed; stop()'s trailing deleteToken is caught inside the
/// service (no default app here) and must not disturb the pins.
void main() {
  late _RecordingTransport transport;

  setUp(() {
    transport = _RecordingTransport();
  });

  FcmRegistrationService buildService({
    required Future<AuthorizationStatus> Function() permission,
    required Future<String?> Function() token,
    Stream<String> Function()? tokenRefreshStream,
  }) => FcmRegistrationService(
    transport: transport,
    hasSupabaseSession: () async => true,
    resolveToken: () async => 'jwt-1',
    companyId: 'supplies',
    isAndroid: true,
    initFirebase: () async {},
    requestPermission: permission,
    getFcmToken: token,
    tokenRefreshStream: tokenRefreshStream ?? () => const Stream.empty(),
  );

  test(
    'start() then stop() unregisters the initially-registered token',
    () async {
      final svc = buildService(
        permission: () async => AuthorizationStatus.authorized,
        token: () async => 'tok-init',
      );
      await svc.start();
      expect(transport.registerCalls, 1);
      expect(transport.registeredTokens, ['tok-init']);

      await svc.stop();
      expect(transport.unregisterCalls, 1);
      expect(transport.unregistered, [(token: 'tok-init', jwt: 'jwt-1')]);
    },
  );

  test('a FAILED register records nothing: stop() never unregisters', () async {
    transport.registerError = const FcmTokenTransportException('HTTP 500');
    final svc = buildService(
      permission: () async => AuthorizationStatus.authorized,
      token: () async => 'tok-init',
    );
    await svc.start(); // must NOT throw
    expect(transport.registerCalls, 1);
    expect(transport.registeredTokens, isEmpty);

    await svc.stop(); // _active was released by the failure: early-return
    expect(transport.unregisterCalls, 0);
  });

  test('the refresh path still records: stop() unregisters the REFRESHED '
      'token', () async {
    final refresh = StreamController<String>();
    addTearDown(refresh.close);
    final svc = buildService(
      permission: () async => AuthorizationStatus.authorized,
      token: () async => 'tok-init',
      tokenRefreshStream: () => refresh.stream,
    );
    await svc.start();
    refresh.add('tok-2');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(transport.registerCalls, 2);

    await svc.stop();
    expect(transport.unregistered, [(token: 'tok-2', jwt: 'jwt-1')]);
  });

  test(
    'stop() is restart-safe: a second stop() does not unregister twice',
    () async {
      final svc = buildService(
        permission: () async => AuthorizationStatus.authorized,
        token: () async => 'tok-init',
      );
      await svc.start();
      await svc.stop();
      await svc.stop();
      expect(transport.unregisterCalls, 1);
    },
  );
}

class _RecordingTransport implements FcmTokenTransport {
  int registerCalls = 0;
  int unregisterCalls = 0;
  final List<String> registeredTokens = [];
  final List<({String token, String jwt})> unregistered = [];
  Object? registerError;

  @override
  Future<void> register({
    required String token,
    required String jwt,
    required String companyId,
    required String platform,
    required String app,
    String locale = 'en',
  }) async {
    registerCalls++;
    final err = registerError;
    if (err != null) throw err;
    // Successful registrations only: `registeredTokens` pins what the
    // SERVER saw, so a failed register records nothing (the R-FIX-TAIL
    // guarantee the service mirrors with `_registeredToken`).
    registeredTokens.add(token);
  }

  @override
  Future<void> unregister({required String token, required String jwt}) async {
    unregisterCalls++;
    unregistered.add((token: token, jwt: jwt));
  }
}
