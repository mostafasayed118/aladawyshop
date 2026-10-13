import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

import '../cubit/notifications_cubit.dart';

/// NOTIF N-UI: the app-bar notifications bell  ONE shared widget the four
/// tab pages (catalog/cart/invoices/account) drop into their [AdawyAppBar]
/// actions (PM ruling 2026-10-06, option ب  the shell itself has no AppBar,
/// so the single IMPLEMENTATION point is this file, not a single insertion
/// point). Tap pushes /notifications.
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only  the page
/// around it never rebuilds on unread ticks (NAV N3 lesson). Unread state:
/// filled icon + the error pill  the shared kit [AdawyNavBadge] (REUSE-W1
/// adoption; sharp corner kept via ShopRadius.none). Read state: outline
/// icon, no badge.
class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        final unread = state.unreadCount;
        return IconButton(
          tooltip: str.shopNotifications,
          onPressed: () => context.push('/notifications'),
          icon: unread > 0
              // N-FIX-16: the badge was visually-only semantics — the count
              // Text rides the semantic tree as a LIVE REGION (TalkBack
              // announces every tick). The tooltip string stays untouched
              // (frozen byTooltip pin).
              ? Semantics(
                  liveRegion: true,
                  child: AdawyNavBadge(
                    icon: const Icon(Icons.notifications_rounded),
                    count: unread,
                    borderRadius: ShopRadius.none,
                  ),
                )
              : const Icon(Icons.notifications_none_rounded),
        );
      },
    );
  }
}

