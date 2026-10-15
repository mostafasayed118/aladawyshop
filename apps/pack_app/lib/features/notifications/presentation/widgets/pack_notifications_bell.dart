import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/pack_notifications_cubit.dart';

/// NOTIF 2B-2: the app-bar notifications bell  the shop bell's exact
/// badge language, now via the kit [AdawyNotificationsBell] (KIT-P1 W2;
/// previously the shared [AdawyNavBadge] REUSE-W1 adoption), scoped to the
/// pack host. Tap pushes the top-level /notifications center.
/// Tooltip = packNotifications.
///
/// Signed-out mechanism (the cheap one, disclosed): the admin session is
/// memory-only (AdminAuth), so the bell's initState fires ONE load() —
/// a null token resolves to signedOut=true and the bell renders NOTHING
/// (no network auth calls, no restore() from the bell). The bell appears
/// once an in-memory admin session exists this launch (console
/// restore/sign-in posture) or on any later About rebuild that re-fires
/// initState. The hiding stays caller-side (KIT-P1: no new plumbing — the
/// cubit already exposes [PackNotificationsState.signedOut]).
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only  the
/// page around it never rebuilds on unread ticks (NAV N3 lesson).
class PackNotificationsBell extends StatefulWidget {
  const PackNotificationsBell({super.key});

  @override
  State<PackNotificationsBell> createState() => _PackNotificationsBellState();
}

class _PackNotificationsBellState extends State<PackNotificationsBell> {
  @override
  void initState() {
    super.initState();
    // provider read is initState-safe (no dependency); fire-and-forget —
    // the live-read fetch decides badge vs badge-less vs hidden.
    unawaited(context.read<PackNotificationsCubit>().load());
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<PackNotificationsCubit, PackNotificationsState>(
      builder: (context, state) {
        if (state.signedOut) return const SizedBox.shrink();
        return AdawyNotificationsBell(
          unreadCount: state.unreadCount,
          tooltip: str.packNotifications,
          onTap: () => context.push('/notifications'),
        );
      },
    );
  }
}
