import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'shared/routing/router.dart';

/// Aladawy Print app — company app 3 (print business line). Composition
/// only: the shared shell (theme, locale, demo controls) lives in adawy_ui
/// (TASK APP-SHELL); the router factory stays print-owned (fresh GoRouter
/// per instance).
class PrintApp extends StatelessWidget {
  const PrintApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AdawyAppShell(title: 'Aladawy Print', buildRouter: buildPrintRouter);
  }
}
