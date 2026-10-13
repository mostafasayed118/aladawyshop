import 'dart:async';

/// Coalescing timer for keystroke-driven work (REUSE-W1 A2): each [run]
/// cancels the pending timer first, so [action] fires ONCE [delay] after
/// the last call (the 250ms search debounce every catalog/search page had
/// hand-rolled). Pure `dart:async`  no Flutter imports. [dispose] cancels
/// any pending run at teardown.
class Debouncer {
  Debouncer({this.delay = const Duration(milliseconds: 250)});

  /// Quiet period between the last [run] call and [action] firing.
  final Duration delay;

  Timer? _timer;

  /// Cancels any pending run and schedules [action] after [delay].
  void run(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  /// Stops a pending run (its action never fires); no-op when idle.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Teardown: cancel any pending run.
  void dispose() => cancel();
}
