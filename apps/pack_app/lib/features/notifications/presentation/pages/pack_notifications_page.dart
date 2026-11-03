import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/pack_notification.dart';
import '../cubit/pack_notifications_cubit.dart';

/// NOTIF 2B-2: the pack admin notification center  a pushed TOP-LEVEL
/// route ('/notifications', pack's /admin precedent: a secondary screen,
/// not a shell branch) over the app-level [PackNotificationsCubit]
/// (get_it lazySingleton shared with the bell via BlocProvider.value —
/// AdawyAppShell has no provider insertion point and adawy_ui is out of
/// scope). LIVE-READ, no cache: initState fires ONE load(), the pull
/// re-fetches, and the mark-all-read/tap receipts are pessimistic.
///
/// Day-grouped (اليوم/أمس/monthHeader  history's date language);
/// unread rows use the chat-inbox language (bold title + primaryContainer tint).
/// KIT-W1 W1: grouping + tiles now ride the shared [AdawyNotificationsList]
///  rows map to [AdawyNotificationItem] at this page's mapping site, and
/// the per-type copy, mark-read receipt and clock all stay app-side.
class PackNotificationsPage extends StatefulWidget {
  /// Injectable clock  day grouping is calendar-day local; the frozen
  /// suite never injects it, tests may pin it later.
  final DateTime Function()? clock;

  const PackNotificationsPage({super.key, this.clock});

  @override
  State<PackNotificationsPage> createState() => _PackNotificationsPageState();
}

class _PackNotificationsPageState extends State<PackNotificationsPage> {
  @override
  void initState() {
    super.initState();
    // provider read is initState-safe (no dependency); fire-and-forget —
    // the live-read fetch paints when it lands (no pumpAndSettle anywhere).
    unawaited(context.read<PackNotificationsCubit>().load());
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.packNotifications,
        actions: [
          // markAllRead  visible only while something is unread; the
          // pessimistic receipt stamps every unread id in ONE RPC.
          BlocBuilder<PackNotificationsCubit, PackNotificationsState>(
            builder: (context, state) {
              if (state.unreadCount <= 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () =>
                    context.read<PackNotificationsCubit>().markRead([
                      for (final n in state.rows)
                        if (n.readAt == null) n.id,
                    ]),
                child: Text(str.packMarkAllRead),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<PackNotificationsCubit, PackNotificationsState>(
        builder: (context, state) {
          if (state.rows.isEmpty) {
            // Frozen l10n has NO failure copy (2B-0 keys only)  an offline
            // or malformed fetch surfaces as this same empty state
            // (disclosed; the pull-to-refresh is the retry affordance).
            return AdawyEmptyState(
              title: str.packNotificationsEmpty,
              icon: Icons.notifications_none_rounded,
            );
          }
          return AdawyNotificationsList(
            items: [for (final n in state.rows) _toItem(n, str)],
            now: widget.clock ?? DateTime.now,
            onRefresh: () => context.read<PackNotificationsCubit>().refresh(),
            onOpen: _open,
          );
        },
      ),
    );
  }

  /// Row tap: the pessimistic read receipt fires first (fire-and-forget —
  /// the RPC runs before the local flag flips, so the badge only ticks on
  /// success).
  ///
  /// NOTIF 2B-2 DISCLOSURE: the payload's quote_id has NO pack detail
  /// route today  tap intentionally navigates NOWHERE (no invented
  /// navigation); the mark-read is the only behavior.
  void _open(BuildContext context, AdawyNotificationItem item) {
    if (!item.read) {
      unawaited(context.read<PackNotificationsCubit>().markRead([item.id]));
    }
  }

  /// KIT-W1 W1 mapping: the pre-kit tile's title/body logic VERBATIM — the
  /// producer title ternary, the payload subtitle join (ref • customer •
  /// contact), the producer leading-icon conditional; the model's createdAt
  /// is already a DateTime (pass-through).
  AdawyNotificationItem _toItem(PackNotification n, AppStrings str) {
    final isQuote = n.type == 'pack_quote_submitted';
    final title = isQuote ? str.packNotifSubmitted : n.type;
    final payload = n.payload;
    final body = [
      ?_text(payload['ref']),
      ?_text(payload['customer']),
      ?_text(payload['contact']),
    ].join(' • ');
    return AdawyNotificationItem(
      id: n.id,
      title: title,
      body: body,
      createdAt: n.createdAt,
      read: n.readAt != null,
      icon: isQuote ? Icons.receipt_long_outlined : null,
    );
  }
}

/// The pre-kit tile's null/empty-to-null payload coercion (KIT-W1 W1:
/// moved to the mapping site verbatim).
String? _text(Object? v) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? null : s;
}
