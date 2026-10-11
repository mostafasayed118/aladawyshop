import 'dart:ui' show PlatformDispatcher;

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'injection.dart';
import 'shared/routing/build_group_router.dart';

Future<void> main() async {
  await adawyRunWithSentry(
    dsn: const String.fromEnvironment('SENTRY_DSN'),
    appRunner: () async {
      adawyPreviewBinding(); // define on → DevicePreview binding; else plain boot
      // STARTUP-TRACE-SPLIT: DI cost visible per phase (no-op when Sentry
      // is disabled — fail-closed).
      await adawyTraceStartupPhase<void>('initDI', () async {
        await initDI();
      });
      // ONBOARDING-S2c: the boot decision happens HERE (async, before the
      // router exists) — cold entry at the ROOT route only (the splash's
      // splashForColdEntry predicate, inline: deep links bypass and never
      // mark seen) + stored version below the current one (null = 0, so
      // existing installs see it once).
      // STARTUP-TRACE-SPLIT: storage-read cost visible as its own phase.
      final seenOnboarding = await adawyTraceStartupPhase<int>(
        'onboarding-read',
        () async => await onboardingVersionStore.read() ?? 0,
      );
      final routeName = PlatformDispatcher.instance.defaultRouteName;
      final onboardingPending =
          (routeName.isEmpty || routeName == '/') &&
          seenOnboarding < kOnboardingVersion;
      // STARTUP-TRACE-SPLIT: first-frame cost visible as its own phase
      // (runApp call; the SDK's auto app-start covers native→first-frame).
      await adawyTraceStartupPhase<void>('runApp', () async {
        runApp(
          // Device frames behind the DEVICE_PREVIEW dart-define (adawy_ui gate):
          // flutter run --dart-define=DEVICE_PREVIEW=true — off by default,
          // release-safe pass-through.
          adawyPreview(app: GroupApp(onboardingPending: onboardingPending)),
        );
      });
    },
  );
}
