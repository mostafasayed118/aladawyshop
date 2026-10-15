import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/notifications_cubit.dart';

/// NOTIF 2B-1: the app-bar notifications bell  ONE shared widget the three
/// tab pages (home/companies/chat) drop into their [AdawyAppBar] actions
/// (the shop mirror's ruling  the shell itself has no AppBar, so the
/// single IMPLEMENTATION point is this file, not a single insertion point).
/// Tap pushes /notifications.
///
/// KIT-P1 W2: the icon/badge/liveRegion render moved to the kit
/// [AdawyNotificationsBell] (bloc-free); this file keeps the bloc wiring +
/// route. The kit's liveRegion default (true) gives group the unread-tick
/// announcement shop already had (N-FIX-16 parity).
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only  the
/// page around it never rebuilds on unread ticks (NAV N3 lesson).
class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        return AdawyNotificationsBell(
          unreadCount: state.unreadCount,
          tooltip: str.groupNotifications,
          onTap: () => context.push('/notifications'),
        );
      },
    );
  }
}
