import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'shared/routing/build_group_router.dart';

/// Adawy Group portfolio app — company app 3 of 10 (tenant company_id='group').
/// 3-tab shell (home / companies / chat). Composition only: the shared shell
/// (theme, locale, demo controls) lives in adawy_ui (TASK APP-SHELL, same as
/// pack_app); the router factory stays group-owned (fresh GoRouter per
/// instance).
class GroupApp extends StatelessWidget {
  const GroupApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AdawyAppShell(title: 'Adawy Group', buildRouter: buildGroupRouter);
  }
}
