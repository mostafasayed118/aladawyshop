import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/pack_notifications_cubit.dart';

/// NOTIF 2B-2: the app-bar notifications bell — the shop bell's exact
/// badge language (scheme.error pill, 99+ cap, PositionedDirectional over
/// a Stack — mirrored locally; NO kit edits), scoped to the pack host.
/// The bell shows ONLY the count badge; tap pushes the top-level
/// /notifications center. Tooltip = packNotifications.
///
/// Signed-out mechanism (the cheap one, disclosed): the admin session is
/// memory-only (AdminAuth), so the bell's initState fires ONE load() —
/// a null token resolves to signedOut=true and the bell renders NOTHING
/// (no network auth calls, no restore() from the bell). The bell appears
/// once an in-memory admin session exists this launch (console
/// restore/sign-in posture) or on any later About rebuild that re-fires
/// initState.
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only — the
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
        final unread = state.unreadCount;
        return IconButton(
          tooltip: str.packNotifications,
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
