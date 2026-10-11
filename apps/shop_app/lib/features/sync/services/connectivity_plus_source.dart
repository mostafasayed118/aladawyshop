import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'package:shop_app/features/sync/services/connectivity.dart';

/// PRODUCTION [SyncConnectivity] over connectivity_plus (SYNC-LIVE-HARDEN
/// commit 1).
///
/// HONESTY RULE  read before trusting this class: interface-up is a
/// TRIGGER, not proof of reachability. "There is a network interface" says
/// nothing about whether Supabase answers; the push RESULT (ack / retryable
/// backoff / terminal failed / manual retry) remains the ground truth for
/// sync health. Never interpret `isOnline == true` as "the server is
/// reachable", and never claim "online" beyond what the stream says.
///
/// Mapping contract: `none` (no interface) -> false; ANY interface
/// (wifi/mobile/ethernet/bluetooth/vpn/satellite) -> true. Same-state events
/// are deduped here so the cubit never sees a duplicate transition
/// (defense in depth  the cubit's own offline->online guard also holds).
class PlusConnectivitySource implements SyncConnectivity {
  late final StreamSubscription<List<ConnectivityResult>> _sourceSub;
  final _controller = StreamController<bool>.broadcast();
  bool _online;

  /// S-FIX-9: set by every STREAM event (never by create()'s check prime)
  ///  the stale-check guard in [create] reads it.
  bool _sawEvent = false;

  /// Test seam (scannerBuilder house pattern): the plugin is NEVER
  /// constructed here  callers inject the plugin's result stream.
  /// [initialOnline] is the pre-stream baseline (create() primes it from
  /// checkConnectivity; the raw constructor starts unknown => false).
  PlusConnectivitySource({
    required Stream<List<ConnectivityResult>> source,
    bool initialOnline = false,
  }) : _online = initialOnline {
    _sourceSub = source.listen(
      _onSourceEvent,
      // S-FIX-10: an upstream error must not escape to the zone (the source
      // would go deaf with a frozen online state). Keep the last known
      // state, log loudly. (A real ERROR CHANNEL on the SyncConnectivity
      // contract is a core contract change  owner decision, noted, not
      // implemented here.)
      onError: (Object e, StackTrace s) => AdawyLog.warning(
        'code=sync.connectivity_source_error err=${e.runtimeType}',
        context: 'sync.connectivity',
      ),
    );
  }

  /// Real composition. Subscribes FIRST so no change event can be lost
  /// between listen and check; the check then only fills the baseline
  /// (deduped  an equal check result emits nothing). Awaited by
  /// injection.dart BEFORE the SyncCubit exists, so the cubit's initial
  /// `online` state is real and the priming emit can never be misread by
  /// the cubit as an offline->online reconnect (no double initialSync at
  /// app open).
  static Future<PlusConnectivitySource> create() async {
    final plugin = Connectivity();
    final src = PlusConnectivitySource(source: plugin.onConnectivityChanged);
    final checked = await plugin.checkConnectivity();
    // S-FIX-9: the check raced the subscription  a real stream event
    // accepted while it was in flight is the truth; applying the (now
    // possibly stale) check result could revert it (false reconnect while
    // offline). The check applies only when no event arrived yet.
    if (!src._sawEvent) src._accept(checked);
    return src;
  }

  void _onSourceEvent(List<ConnectivityResult> results) {
    _sawEvent = true;
    _accept(results);
  }

  void _accept(List<ConnectivityResult> results) {
    final up = results.any((r) => r != ConnectivityResult.none);
    if (up == _online) return;
    _online = up;
    _controller.add(up);
  }

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> get stream => _controller.stream;

  @override
  void dispose() {
    _sourceSub.cancel();
    _controller.close();
  }
}
