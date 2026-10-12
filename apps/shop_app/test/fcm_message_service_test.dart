import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/notifications/data/fcm_message_service.dart';

/// 2C-3 (Option 1) FCM tap service — the lifecycle/guard matrix over the
/// injectable step seam (firebase init / initial message / opened stream /
/// mount barrier), so no Firebase channel is ever constructed here:
///
/// - EVERY tap (background or terminated) emits exactly one destination
///   event, payload never read;
/// - the terminated (cold) tap fires only AFTER the mount barrier (the
///   app must be mounted and routable first);
/// - stop() drops the subscriptions (restart-safe); a second start() never
///   double-subscribes; dispose() is terminal.
///
/// The platform guard is pinned `isAndroid: true` — the Windows test host
/// must exercise the SAME matrix a device does (registration-test precedent).
///
/// Each test owns a FRESH [_Harness] (its own opened-stream controller +
/// event log): the services under test stay active across tests otherwise
/// and every active one would echo into a shared log.
void main() {
  test('a background tap emits exactly one destination event', () async {
    final h = _Harness();
    await h.start();

    h.opened.add(
      RemoteMessage(
        data: <String, dynamic>{
          'payload': '{"title":"x"}', // Option 1: NEVER decoded
        },
      ),
    );
    await h.drain();

    expect(h.events.length, 1);
  });

  test(
    'a terminated (initial) tap fires only after the mount barrier',
    () async {
      final barrierGate = Completer<void>();
      var barrierCalls = 0;
      final h = _Harness(
        initialMessage: () async =>
            RemoteMessage(data: <String, dynamic>{'k': 'v'}),
        mountBarrier: () async {
          barrierCalls++;
          await barrierGate.future;
        },
      );
      final starting = h.start();
      await Future<void>.delayed(Duration.zero); // run start() up to the gate

      expect(barrierCalls, 1);
      expect(h.events, isEmpty); // no event while parked on the barrier

      barrierGate.complete();
      await starting;
      await h.drain();
      expect(h.events.length, 1);
    },
  );

  test('a normal cold boot (null initial message) never emits', () async {
    final h = _Harness();
    await h.start();
    await h.drain();
    expect(h.events, isEmpty);
  });

  test('stop() cancels: late taps emit nothing; start() re-arms', () async {
    final h = _Harness();
    await h.start();
    await h.stop();

    h.opened.add(RemoteMessage());
    await h.drain();
    expect(h.events, isEmpty);

    await h.start(); // restart-safe
    h.opened.add(RemoteMessage());
    await h.drain();
    expect(h.events.length, 1);
  });

  test('a second start() does not double-subscribe', () async {
    final h = _Harness();
    await h.start();
    await h.start();

    expect(h.openedFactoryCalls, 1);
    h.opened.add(RemoteMessage());
    await h.drain();
    expect(h.events.length, 1);
  });

  test('the platform guard: a non-Android host never arms', () async {
    final h = _Harness(isAndroid: false);
    await h.start();
    expect(h.initCalls, 0);
    expect(h.openedFactoryCalls, 0);
    h.opened.add(RemoteMessage());
    await h.drain();
    expect(h.events, isEmpty);
  });

  test(
    'dispose() is terminal: the stream closes and start() is a no-op',
    () async {
      final h = _Harness();
      await h.start();
      await h.dispose();

      await expectLater(h.service.taps, emitsDone);
      await h.start();
      expect(h.initCalls, 1); // the dispose-guarded start never re-ran
    },
  );
}

/// One test's world: a fresh service over fresh fakes, plus the tap log.
class _Harness {
  _Harness({
    Future<RemoteMessage?> Function()? initialMessage,
    Future<void> Function()? mountBarrier,
    bool isAndroid = true,
  }) {
    service = FcmMessageService(
      isAndroid: isAndroid,
      initFirebase: () async {
        initCalls++;
      },
      initialMessage: initialMessage ?? () async => null,
      messageOpenedApp: () {
        openedFactoryCalls++;
        return opened.stream;
      },
      mountBarrier: mountBarrier ?? () async {},
    );
    sub = service.taps.listen(events.add);
  }

  late final FcmMessageService service;
  late final StreamSubscription<void> sub;
  final opened = StreamController<RemoteMessage>.broadcast();
  final events = <void>[];
  int openedFactoryCalls = 0;
  int initCalls = 0;

  Future<void> start() => service.start();
  Future<void> stop() => service.stop();
  Future<void> dispose() async {
    await service.dispose();
  }

  Future<void> drain() => pumpEventQueue();
}
