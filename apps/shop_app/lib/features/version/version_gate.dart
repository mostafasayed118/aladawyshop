import 'package:flutter/foundation.dart';

import 'app_version.dart';
import 'data/min_version_transport.dart';
import 'domain/semver_compare.dart';
import 'store_launcher.dart';

/// The gate's verdict  a closed three-value set, emitted through the ONE
/// [VersionGate.state] notifier (NOT a stream — FakeAsync teardown hazard
/// rule). idle = no update needed / fetch failed (fail-open); soft =
/// dismissible banner; hard = non-dismissible sheet.
enum VersionGateState { idle, soft, hard }

/// TIPS-4 orchestrator: a PLAIN class, deliberately NOT a cubit  there is
/// no streamable state here, only a single [ValueNotifier] the home page
/// listens to (disclosed in the report). `load()` is fire-and-forget, called
/// ONCE per app start from the home entry AFTER the first frame (never
/// blocks boot); the internal single-shot guard makes later calls (home
/// remounts) no-ops, which is what "once per app start" means  the next
/// app start re-checks.
class VersionGate {
  VersionGate({
    required this.transport,
    required this.launcher,
    required this.isAndroid,
    this.localVersion = kShopAppVersion,
  });

  final MinVersionTransport transport;

  /// The store-page launcher (Android-only posture; iOS deferred).
  final UpdateLauncher launcher;

  /// True on Android, the ONLY platform with a store handler (market://).
  final bool isAndroid;

  /// The LOCAL side of the comparison (the code constant).
  final String localVersion;

  /// The single state signal. Never re-created; the home page listens while
  /// mounted and the app-lifetime gate outlives it (listeners are removed
  /// in the page's dispose).
  final ValueNotifier<VersionGateState> state = ValueNotifier(
    VersionGateState.idle,
  );

  bool _loadStarted = false;

  /// Fire-and-forget: fetch the server row, compare, emit soft/hard. ANY
  /// transport failure already collapsed to null inside the transport  a
  /// null row (or an equal/newer local version) leaves [state] idle:
  /// FAIL-OPEN, even for a hard server row (never brick on a backend
  /// problem).
  Future<void> load() async {
    if (_loadStarted) return; // ONCE per app start
    _loadStarted = true;
    // Android-only: no store handler off Android (FCM precedent: fcm_registration_service.dart:76).
    if (!isAndroid) return;
    final row = await transport.fetchShopMinVersion();
    if (row == null) return;
    if (compareSemver(localVersion, row.minVersion) >= 0) return;
    state.value = row.hard ? VersionGateState.hard : VersionGateState.soft;
  }

  /// [لاحقًا] on the soft banner  dismissal for THIS session only (the
  /// in-memory flag dies with the process; the next app start re-checks).
  /// A hard verdict is NEVER dismissible.
  void dismissSoft() {
    if (state.value == VersionGateState.soft) {
      state.value = VersionGateState.idle;
    }
  }

  /// [حدّث الآن] on either surface  delegates to the injected launcher.
  void openStore() => launcher.openStorePage();

  /// Test teardown only  the production gate is an app-lifetime singleton.
  @visibleForTesting
  void dispose() => state.dispose();
}
