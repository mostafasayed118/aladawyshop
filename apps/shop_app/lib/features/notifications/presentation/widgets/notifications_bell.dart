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
/// KIT-P1 W2: the icon/badge/liveRegion render moved to the kit
/// [AdawyNotificationsBell] (bloc-free); this file keeps the bloc wiring +
/// route + the identity sharp corner.
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only  the page
/// around it never rebuilds on unread ticks (NAV N3 lesson). N-FIX-16's
/// liveRegion semantics is ABSORBED by the kit (default true  the count
/// Text still rides the semantic tree as a LIVE REGION; the tooltip string
/// stays untouched, frozen byTooltip pin). Read state: outline icon, no
/// badge.
class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        return AdawyNotificationsBell(
          unreadCount: state.unreadCount,
          tooltip: str.shopNotifications,
          onTap: () => context.push('/notifications'),
          badgeBorderRadius: ShopRadius.none,
        );
      },
    );
  }
}
