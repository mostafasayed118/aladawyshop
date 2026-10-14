import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'features/splash/presentation/splash_page.dart';
import 'injection.dart';
import 'shared/data/onboarding_version_store.dart';

Future<void> main() async {
  await adawyRunWithSentry(
    dsn: const String.fromEnvironment('SENTRY_DSN'),
    appRunner: () async {
      adawyPreviewBinding(); // define on → DevicePreview binding; else plain boot
      // window_manager is desktop-only: on Android/iOS its method channel has no
      // implementation (MissingPluginException)  the OS owns the window there.
      // STARTUP-TRACE-SPLIT: window cost visible as its own phase (no-op
      // when Sentry is disabled  fail-closed).
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        await adawyTraceStartupPhase<void>('windowManager', () async {
          await windowManager.ensureInitialized();
          const options = WindowOptions(
            size: Size(1280, 800),
            minimumSize: Size(960, 640),
            center: true,
          );
          await windowManager.waitUntilReadyToShow(options, () async {
            await windowManager.show();
            await windowManager.focus();
          });
        });
      }
      // STARTUP-TRACE-SPLIT: DI cost visible per phase.
      await adawyTraceStartupPhase<void>('initDI', () async {
        await initDI();
      });
      // SHOP-SPLASH-HANDOFF: decode-warm the splash brand PNGs while the NATIVE
      // launch screen still owns the display  Flutter's first frame then paints
      // the wordmark instantly (no blank frame at the native→Flutter handoff).
      // Best-effort inside; failures never block boot beyond the decode itself.
      // STARTUP-TRACE-SPLIT: prewarm cost visible as its own phase.
      await adawyTraceStartupPhase<void>('prewarmSplashBrand', () async {
        await prewarmSplashBrand();
      });
      // ONBOARDING-S2c: the boot decision happens HERE (async, before the
      // router exists  the gate reads state, never storage). Cold entry at
      // the ROOT route only (the splash's own predicate: deep links bypass
      // and never mark seen) + stored version below the current one (null =
      // 0, so existing installs see it once).
      // STARTUP-TRACE-SPLIT: storage-read cost visible as its own phase.
      final seenOnboarding = await adawyTraceStartupPhase<int>(
        'onboarding-read',
        () async => await const SharedPrefsOnboardingVersionStore().read() ?? 0,
      );
      final onboardingPending = adawyOnboardingPending(
        coldEntry: splashForColdEntry(
          PlatformDispatcher.instance.defaultRouteName,
        ),
        seenVersion: seenOnboarding,
        currentVersion: kOnboardingVersion,
      );
      // STARTUP-TRACE-SPLIT: first-frame cost visible as its own phase
      // (runApp call; the SDK's auto app-start covers native→first-frame).
      await adawyTraceStartupPhase<void>('runApp', () async {
        runApp(
          // Device frames behind the DEVICE_PREVIEW dart-define (adawy_ui gate):
          // flutter run --dart-define=DEVICE_PREVIEW=true  off by default,
          // release-safe pass-through.
          adawyPreview(app: ShopApp(onboardingPending: onboardingPending)),
        );
      });
    },
  );
}
