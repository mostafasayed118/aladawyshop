import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/print_notifications_cubit.dart';

/// NOTIF 2B-3: the app-bar notifications bell — the shop bell's exact
/// badge language (scheme.error pill, 99+ cap, PositionedDirectional over
/// a Stack — mirrored locally; NO kit edits), scoped to the print host.
/// The bell shows ONLY the count badge; tap pushes the top-level
/// /notifications center. Tooltip = printNotifications.
///
/// Signed-out mechanism (the cheap one, disclosed): the admin session's
/// access token is memory-only (AdminAuth), so the bell's initState fires
/// ONE load() — a null token resolves to signedOut=true and the bell
/// renders NOTHING (no network auth calls, and NO auth.restore() from the
/// bell — restore() is a network refresh exchange; it stays owned by the
/// console's cubit boot() when /admin is pushed). The bell appears once an
/// in-memory admin session exists this launch (console sign-in/restore
/// posture) or on any later About rebuild that re-fires initState.
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only — the
/// page around it never rebuilds on unread ticks (NAV N3 lesson).
class PrintNotificationsBell extends StatefulWidget {
  const PrintNotificationsBell({super.key});

  @override
  State<PrintNotificationsBell> createState() => _PrintNotificationsBellState();
}

class _PrintNotificationsBellState extends State<PrintNotificationsBell> {
  @override
  void initState() {
    super.initState();
    // provider read is initState-safe (no dependency); fire-and-forget —
    // the live-read fetch decides badge vs badge-less vs hidden.
    unawaited(context.read<PrintNotificationsCubit>().load());
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<PrintNotificationsCubit, PrintNotificationsState>(
      builder: (context, state) {
        if (state.signedOut) return const SizedBox.shrink();
        final unread = state.unreadCount;
        return IconButton(
          tooltip: str.printNotifications,
          onPressed: () => context.push('/notifications'),
          icon: unread > 0
              ? _UnreadBellBadge(count: unread)
              : const Icon(Icons.notifications_none_rounded),
        );
      },
    );
  }
}

/// The nav badge's pill language, mirrored locally from shop's bell
/// (adawy_bottom_nav.dart `_icon` badge branch): scheme.error rounded
/// pill, onError 9px w700 text, 99+ saturation, direction-aware end
/// overhang that never shifts the icon. Theme-only colors (HARD RULE 2).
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
              borderRadius: BorderRadius.circular(7),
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
