import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/routing/router.dart';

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
    // R-FIX-8: the failure is no longer SILENT  the non-dismissible hard
    // sheet would otherwise leave the user stuck with zero feedback. The
    // error surfaces as a snackbar through the ROOT messenger (the gate
    // sheet guarantees no page-scoped messenger; the router.dart draft-
    // restore pattern), read rows' guard = silent no-op. Success stays
    // silent  the app is backgrounding into the store.
    unawaited(
      _channel.invokeMethod<void>('openStore').onError((_, _) {
        final ctx = rootScaffoldMessengerKey.currentContext;
        if (ctx == null || !ctx.mounted) return;
        rootScaffoldMessengerKey.currentState!.showSnackBar(
          SnackBar(content: Text(ctx.str.storeOpenFailed)),
        );
      }),
    );
  }
}
