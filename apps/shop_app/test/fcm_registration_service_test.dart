import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart'
    show AuthorizationStatus;
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/notifications/data/fcm_registration_service.dart';
import 'package:shop_app/features/notifications/data/fcm_token_transport.dart';

/// NOTIF N-FIX-4/5 FCM registration gates — the failure/retry/guard matrix
/// over the injectable step seam (firebase init / permission / token), so
/// no Firebase channel is ever constructed here:
///
/// - every failure exit of start() releases the lifecycle (`_active` reset)
///   so the documented "retry on next session acquire" actually fires;
/// - a stop() racing an in-flight start() wins: the stale start() never
///   re-registers a signed-out device.
///
/// The platform guard is pinned `isAndroid: true` — the Windows test host
/// must exercise the SAME matrix a device does (VersionGate precedent).
void main() {
  late _FakeTransport transport;

  setUp(() {
    transport = _FakeTransport();
  });

  FcmRegistrationService buildService({
    Future<void> Function()? init,
    required Future<AuthorizationStatus> Function() permission,
    required Future<String?> Function() token,
  }) => FcmRegistrationService(
    transport: transport,
    hasSupabaseSession: () async => true,
    resolveToken: () async => 'jwt-1',
    companyId: 'supplies',
    isAndroid: true,
    initFirebase: init ?? () async {}, // tests never touch a Firebase channel
    requestPermission: permission,
    getFcmToken: token,
    tokenRefreshStream: () => const Stream<String>.empty(),
  );

  test(
    'permission denied: _active resets — the next start() retries',
    () async {
      var permissionCalls = 0;
      final svc = buildService(
        permission: () async {
          permissionCalls++;
          return AuthorizationStatus.denied;
        },
        token: () async => throw StateError('unreachable after denial'),
      );
      await svc.start();
      await svc.start(); // stuck _active would early-return here (the bug)
      expect(permissionCalls, 2);
      expect(transport.registerCalls, 0);
    },
  );

  test('token null: _active resets — the next start() re-fetches', () async {
    var tokenCalls = 0;
    final svc = buildService(
      permission: () async => AuthorizationStatus.authorized,
      token: () async {
        tokenCalls++;
        return null;
      },
    );
    await svc.start();
    await svc.start();
    expect(tokenCalls, 2);
    expect(transport.registerCalls, 0);
  });

  test('register throw: _active resets — the next start() retries', () async {
    var tokenCalls = 0;
    transport.registerError = const FcmTokenTransportException('HTTP 500');
    final svc = buildService(
      permission: () async => AuthorizationStatus.authorized,
      token: () async {
        tokenCalls++;
        return 'tok-1';
      },
    );
    await svc.start(); // must NOT throw
    await svc.start();
    expect(tokenCalls, 2);
    expect(transport.registerCalls, 2);
  });

  test('stop() mid-start: the stale start() never registers', () async {
    final initGate = Completer<void>();
    var permissionCalls = 0;
    var tokenCalls = 0;
    final svc = buildService(
      init: () => initGate.future,
      permission: () async {
        permissionCalls++;
        return AuthorizationStatus.authorized;
      },
      token: () async {
        tokenCalls++;
        return 'tok-1';
      },
    );
    final starting = svc.start(); // parks on the init gate
    await Future<void>.delayed(Duration.zero);
    await svc.stop(); // sign-out wins the race while start() is parked
    initGate.complete();
    await starting;
    // Every post-await guard fires: no permission, no token, no register.
    expect(permissionCalls, 0);
    expect(tokenCalls, 0);
    expect(transport.registerCalls, 0);
  });
}

class _FakeTransport implements FcmTokenTransport {
  int registerCalls = 0;
  int unregisterCalls = 0;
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
  }

  @override
  Future<void> unregister({required String token, required String jwt}) async {
    unregisterCalls++;
  }
}
