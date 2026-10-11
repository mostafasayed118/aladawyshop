import 'dart:async';

import 'package:flutter/services.dart';

/// TIPS-4: the store-launch seam  the ONLY platform-channel-backed code in
/// the version feature (house pattern: channel code behind an injectable
/// seam; tests fake [UpdateLauncher] outright and the channel is NEVER
/// touched in tests). Android-only (mirrors the 2C-2 Android-only posture;
/// iOS deferred  disclosed in the report).
abstract class UpdateLauncher {
  void openStorePage();
}

/// The real launcher: `shop.app/updater` / `openStore`  the Kotlin side
/// (MainActivity.kt) opens ACTION_VIEW `market://details?id=<applicationId>`
/// with an https Play fallback when no market app answers.
class PlatformUpdateLauncher implements UpdateLauncher {
  const PlatformUpdateLauncher();

  static const MethodChannel _channel = MethodChannel('shop.app/updater');

  @override
  void openStorePage() {
    // Fire-and-forget: the app hands off to the store and backgrounds; a
    // channel error (no handler / engine tear-down) must not crash the UI.
    // Best-effort: a missing handler must never become an unhandled zone error.
    unawaited(_channel.invokeMethod<void>('openStore').onError((_, _) {}));
  }
}
