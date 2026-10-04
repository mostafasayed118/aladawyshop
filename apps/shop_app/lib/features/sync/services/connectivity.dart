import 'dart:async';

/// The shop-local connectivity seam (SYNC-LIVE-HARDEN commit 1).
///
/// Narrow contract on purpose: [SyncCubit] consumes ONLY a current
/// online bit + a change stream — it never needs to know WHERE the signal
/// came from. Two implementations live behind it:
/// - [PlusConnectivitySource] (production): connectivity_plus.
/// - [ManualConnectivity] (debug/tests/demo): the manual switch.
/// Injection picks by kDebugMode (injection.dart) — tests never touch a
/// platform channel.
abstract interface class SyncConnectivity {
  /// Current best-known state. Starts `false` (unknown => offline) —
  /// never claim "online" beyond what the source actually said.
  bool get isOnline;

  /// Emits on state CHANGES only (deduped); offline->online is the cubit's
  /// reconnect trigger (sync-design.md §3 trigger 2).
  Stream<bool> get stream;

  void dispose();
}

/// Manual connectivity source — the DEBUG/TEST/demo implementation.
///
/// SYNC-LIVE-HARDEN: no longer a demo stand-in for the whole app — release
/// builds run [PlusConnectivitySource] instead (same seam). This class keeps
/// the manual switch alive in debug builds (sync_banner.dart kDebugMode gate)
/// and in every test (injected, zero platform channels).
/// Foreground-only: flipping the switch never starts background work — it
/// only gates the next trigger.
class ManualConnectivity implements SyncConnectivity {
  bool _online;
  final _controller = StreamController<bool>.broadcast();

  ManualConnectivity({this._online = true});

  @override
  bool get isOnline => _online;
  @override
  Stream<bool> get stream => _controller.stream;

  void setOnline(bool value) {
    if (value == _online) return;
    _online = value;
    _controller.add(value);
  }

  @override
  void dispose() => _controller.close();
}
