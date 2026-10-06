import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/services/connectivity_plus_source.dart';

/// SYNC-LIVE-HARDEN commit 1: the connectivity_plus adapter maps the plugin's
/// `List<ConnectivityResult>` events onto the [SyncConnectivity]
/// `Stream<bool>` contract — `none` -> false, ANY interface -> true, and
/// same-state events are never re-emitted (no spurious cubit re-triggers).
///
/// Plugin seam discipline (scannerBuilder house pattern): tests NEVER
/// construct the real `Connectivity()` plugin — the source stream is
/// injected here, so no platform channel is touched.
void main() {
  late StreamController<List<ConnectivityResult>> source;
  late PlusConnectivitySource conn;

  setUp(() {
    // sync:true so `add` delivers to the adapter's listener within the same
    // microtask window — assertions below still pump the event queue because
    // the adapter's own output controller is an async broadcast.
    source = StreamController<List<ConnectivityResult>>.broadcast(sync: true);
    conn = PlusConnectivitySource(source: source.stream);
  });

  tearDown(() {
    conn.dispose();
    source.close();
  });

  test('starts unknown-offline and emits nothing until a real event', () async {
    final events = <bool>[];
    final sub = conn.stream.listen(events.add);
    await pumpEventQueue();
    expect(conn.isOnline, isFalse);
    expect(
      events,
      isEmpty,
    ); // no invented "online" claim before the plugin speaks
    await sub.cancel();
  });

  test('none -> offline; interface regained -> online', () async {
    final events = <bool>[];
    final sub = conn.stream.listen(events.add);

    source.add(const [ConnectivityResult.none]);
    await pumpEventQueue();
    expect(conn.isOnline, isFalse);

    source.add(const [ConnectivityResult.wifi]);
    await pumpEventQueue();
    expect(conn.isOnline, isTrue);
    // The only emitted event is the none->interface transition.
    expect(events, [true]);
    await sub.cancel();
  });

  test(
    'every interface kind counts as up (mobile, ethernet, satellite, vpn)',
    () async {
      for (final kind in const [
        ConnectivityResult.mobile,
        ConnectivityResult.ethernet,
        ConnectivityResult.satellite,
        ConnectivityResult.vpn,
        ConnectivityResult.bluetooth,
      ]) {
        final events = <bool>[];
        final sub = conn.stream.listen(events.add);
        source.add([kind]);
        await pumpEventQueue();
        expect(conn.isOnline, isTrue, reason: '$kind must map to online');
        expect(events, [true], reason: '$kind must emit the up transition');
        await sub.cancel();
        // Reset to none before the next probe.
        source.add(const [ConnectivityResult.none]);
        await pumpEventQueue();
      }
    },
  );

  test(
    'repeated same-state events never re-emit (no spurious re-triggers)',
    () async {
      final events = <bool>[];
      final sub = conn.stream.listen(events.add);

      source.add(const [ConnectivityResult.wifi]);
      await pumpEventQueue();
      source.add(const [ConnectivityResult.wifi]); // same state
      source.add(const [ConnectivityResult.mobile]); // up -> up, still "online"
      await pumpEventQueue();

      expect(events, [true]);
      expect(conn.isOnline, isTrue);
      await sub.cancel();
    },
  );

  test('interface lost -> false again (full down-up cycle)', () async {
    final events = <bool>[];
    final sub = conn.stream.listen(events.add);

    source.add(const [ConnectivityResult.ethernet]);
    await pumpEventQueue();
    source.add(const [ConnectivityResult.none]);
    await pumpEventQueue();
    source.add(const [ConnectivityResult.wifi]);
    await pumpEventQueue();

    expect(events, [true, false, true]);
    expect(conn.isOnline, isTrue);
    await sub.cancel();
  });
}
