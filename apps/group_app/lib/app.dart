import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'injection.dart';
import 'shared/routing/build_group_router.dart';

/// Adawy Group portfolio app — company app 3 of 10 (tenant company_id='group').
/// 3-tab shell (home / companies / chat). Composition only: the shared shell
/// (theme, locale, demo controls) lives in adawy_ui (TASK APP-SHELL, same as
/// pack_app); the router factory stays group-owned (fresh GoRouter per
/// instance).
class GroupApp extends StatelessWidget {
  const GroupApp({super.key, this.onboardingPending = false});

  /// ONBOARDING-S2c: the boot decision made in main() before the router
  /// exists — default false keeps every direct construction (widget tests
  /// included) byte-identical.
  final bool onboardingPending;

  @override
  Widget build(BuildContext context) {
    // NOTIF 2B-1 (shop N-UI mirror): the notifications cubit lives ABOVE the
    // router — the pushed /notifications center is OUTSIDE the shell
    // subtree, so a shell-level provider could not serve it; one app-run
    // instance serves the tab bells and the center (BlocProvider closes it
    // on dispose). load() on create: cache-first, silent no-op while signed
    // out (no token → zero fetch, realtime never starts); the center's
    // on-open load() is the post-login catch-up.
    return BlocProvider(
      create: (_) => sl<NotificationsCubit>()..load(),
      child: AdawyAppShell(
        title: 'Adawy Group',
        buildRouter: () =>
            buildGroupRouter(onboardingPending: onboardingPending),
      ),
    );
  }
}
