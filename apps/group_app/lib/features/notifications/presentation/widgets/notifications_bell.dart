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
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only  the page
/// around it never rebuilds on unread ticks (NAV N3 lesson). Unread state:
/// filled icon + the error pill  the shared kit [AdawyNavBadge] (REUSE-W1
/// adoption). Read state: outline icon, no badge.
class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        final unread = state.unreadCount;
        return IconButton(
          tooltip: str.groupNotifications,
          onPressed: () => context.push('/notifications'),
          icon: unread > 0
              ? AdawyNavBadge(
                  icon: const Icon(Icons.notifications_rounded),
                  count: unread,
                )
              : const Icon(Icons.notifications_none_rounded),
        );
      },
    );
  }
}

