import 'dart:async';

/// Manual connectivity listener (sync-design.md §3 trigger 2).
///
/// DEMO-ONLY stand-in for `connectivity_plus` (deferred: new package +
/// platform permissions are a separate task). Foreground-only: flipping the
/// switch never starts background work — it only gates the next trigger.
class ManualConnectivity {
  bool _online;
  final _controller = StreamController<bool>.broadcast();

  ManualConnectivity({this._online = true});

  bool get isOnline => _online;
  Stream<bool> get stream => _controller.stream;

  void setOnline(bool value) {
    if (value == _online) return;
    _online = value;
    _controller.add(value);
  }

  void dispose() => _controller.close();
}
