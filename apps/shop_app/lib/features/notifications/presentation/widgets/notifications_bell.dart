import 'package:adawy_l10n/l10n_x.dart';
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
/// filled icon + the error pill (EXACT mirror of AdawyBottomNav's badge
/// shape  PositionedDirectional over a Stack, 99+ cap, scheme.error pill —
/// mirrored locally; NO kit edits). Read state: outline icon, no badge.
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
                  child: _UnreadBellBadge(count: unread),
                )
              : const Icon(Icons.notifications_none_rounded),
        );
      },
    );
  }
}

/// The nav badge's pill language, mirrored locally (adawy_bottom_nav.dart
/// `_icon` badge branch): scheme.error rounded pill, onError 9px w700 text,
/// 99+ saturation, direction-aware end overhang that never shifts the icon.
class _UnreadBellBadge extends StatelessWidget {
  final int count;

  const _UnreadBellBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Icon(Icons.notifications_rounded),
        PositionedDirectional(
          top: -6,
          end: -8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            constraints: const BoxConstraints(minWidth: 14, minHeight: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.error,
              borderRadius: ShopRadius.none,
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              style: TextStyle(
                color: scheme.onError,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
