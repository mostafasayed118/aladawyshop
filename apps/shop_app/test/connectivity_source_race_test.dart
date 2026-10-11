import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/services/connectivity_plus_source.dart';

/// S-FIX-10 (shop bug-hunt SYNC wave): an upstream connectivity error must
/// not escape to the zone and leave the source deaf with a frozen state 
/// the last known state is kept, the failure is logged, and the source
/// keeps working. Additive file  frozen tests untouched.
///
/// (S-FIX-9's stale-check guard lives inside create(), which constructs the
/// real plugin  not unit-testable without a plugin seam; proven by
/// inspection: `_sawEvent` is set by every stream event and the check
/// result applies only when no event arrived.)
void main() {
  test('S-FIX-10: an upstream error keeps the state, the source stays alive', () async {
    final source =
        StreamController<List<ConnectivityResult>>.broadcast(sync: true);
    final conn = PlusConnectivitySource(source: source.stream);
    addTearDown(() {
      conn.dispose();
      source.close();
    });

    final events = <bool>[];
    final sub = conn.stream.listen(events.add);
    source.add(const [ConnectivityResult.wifi]);
    await pumpEventQueue();
    expect(conn.isOnline, isTrue);

    // The upstream blows up  no unhandled zone error (that would fail this
    // test), the last known state is kept.
    source.addError(StateError('upstream-boom'));
    await pumpEventQueue();
    expect(conn.isOnline, isTrue, reason: 'the last known state is kept');

    // The source is NOT deaf: a real event still flows.
    source.add(const [ConnectivityResult.none]);
    await pumpEventQueue();
    expect(conn.isOnline, isFalse);
    expect(events, [true, false]);
    await sub.cancel();
  });
}
