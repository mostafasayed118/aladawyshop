import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'shared/routing/router.dart';

/// Aladawy Pack app — B2B catalog + quote builder (no accounts, no payment,
/// mirrors aladawypack.com). Composition only: the shared shell (theme,
/// locale, demo controls) lives in adawy_ui (TASK APP-SHELL); the router
/// factory stays pack-owned (fresh GoRouter per instance).
class PackApp extends StatelessWidget {
  const PackApp({super.key, this.onboardingPending = false});

  /// ONBOARDING-S2c: the boot decision made in main() before the router
  /// exists — default false keeps every direct construction (widget tests
  /// included) byte-identical.
  final bool onboardingPending;

  @override
  Widget build(BuildContext context) {
    return AdawyAppShell(
      title: 'Aladawy Pack',
      buildRouter: () => buildPackRouter(onboardingPending: onboardingPending),
    );
  }
}
