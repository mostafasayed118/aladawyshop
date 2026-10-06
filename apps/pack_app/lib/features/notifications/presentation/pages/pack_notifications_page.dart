import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/pack_notification.dart';
import '../cubit/pack_notifications_cubit.dart';

/// NOTIF 2B-2: the pack admin notification center — a pushed TOP-LEVEL
/// route ('/notifications', pack's /admin precedent: a secondary screen,
/// not a shell branch) over the app-level [PackNotificationsCubit]
/// (get_it lazySingleton shared with the bell via BlocProvider.value —
/// AdawyAppShell has no provider insertion point and adawy_ui is out of
/// scope). LIVE-READ, no cache: initState fires ONE load(), the pull
/// re-fetches, and the mark-all-read/tap receipts are pessimistic.
///
/// Day-grouped (اليوم/أمس/monthHeader — history's date language, the
/// shop page's exact formatting approach copied, not imported); unread
/// rows use the chat-inbox language (bold title + primaryContainer tint).
class PackNotificationsPage extends StatefulWidget {
  /// Injectable clock — day grouping is calendar-day local; the frozen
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
          // markAllRead — visible only while something is unread; the
          // pessimistic receipt stamps every unread id in ONE RPC.
          BlocBuilder<PackNotificationsCubit, PackNotificationsState>(
            builder: (context, state) {
              if (state.unreadCount <= 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () => context.read<PackNotificationsCubit>().markRead([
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
            // Frozen l10n has NO failure copy (2B-0 keys only) — an offline
            // or malformed fetch surfaces as this same empty state
            // (disclosed; the pull-to-refresh is the retry affordance).
            return AdawyEmptyState(
              title: str.packNotificationsEmpty,
              icon: Icons.notifications_none_rounded,
            );
          }
          return _NotificationsList(
            items: state.rows,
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
  /// route today — tap intentionally navigates NOWHERE (no invented
  /// navigation); the mark-read is the only behavior.
  void _open(BuildContext context, PackNotification n) {
    if (n.readAt == null) {
      unawaited(context.read<PackNotificationsCubit>().markRead([n.id]));
    }
  }
}

/// One flat descriptor per list row — header or notification. The builder
/// indexes this list (lazy BUILD; only the cheap descriptors are eager —
/// the eager collection-for-in-scrollable lesson).
typedef _Entry = ({String? header, PackNotification? row});

class _NotificationsList extends StatelessWidget {
  final List<PackNotification> items;
  final DateTime Function() now;
  final Future<void> Function() onRefresh;
  final void Function(BuildContext, PackNotification) onOpen;

  const _NotificationsList({
    required this.items,
    required this.now,
    required this.onRefresh,
    required this.onOpen,
  });

  /// Rows arrive newest-first (fetch ordered created_at DESC); a
  /// calendar-day boundary opens a new group. Headers: اليوم
  /// (historyToday) / أمس (shopNotifYesterday) / monthHeader(y, m) — the
  /// history's exact date language, copied from the shop page's grouping
  /// helper (NOTIF 2B-2: same approach, pack-local copy — never import
  /// shop).
  List<_Entry> _entries(AppStrings str) {
    final n = now();
    final todayStart = DateTime(n.year, n.month, n.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final out = <_Entry>[];
    for (final item in items) {
      final d = item.createdAt;
      final header = !d.isBefore(todayStart)
          ? str.historyToday
          : !d.isBefore(yesterdayStart)
          ? str.shopNotifYesterday
          : str.monthHeader(d.year, d.month);
      if (out.isEmpty || out.last.header != header) {
        out.add((header: header, row: null));
      }
      out.add((header: null, row: item));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final entries = _entries(str);
    return AdawyContentWidth(
      child: RefreshIndicator(
        // Live-read pull-to-refresh: an honest re-fetch; rows stay as they
        // were on failure. AlwaysScrollable so a short list still accepts
        // the pull.
        onRefresh: onRefresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final e = entries[i];
            final header = e.header;
            if (header != null) {
              return Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.sm,
                ),
                child: Text(
                  header,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              );
            }
            final row = e.row!;
            return _NotificationTile(n: row, onTap: () => onOpen(context, row));
          },
        ),
      ),
    );
  }
}

/// One notification row — chat-inbox unread language, EXACT shop tile
/// posture: bold title + primaryContainer tint, leading CircleAvatar
/// (receipt_long_outlined for the pack_quote_submitted producer /
/// notifications_outlined fallback — an unknown server type echoes
/// verbatim, fail-soft). Subtitle = ref • customer • contact. Trailing =
/// HH:mm (locale-neutral western digits — formatQuoteDate's house norm).
/// AHEM wrap-starvation: every row Text maxLines:1 + ellipsis.
class _NotificationTile extends StatelessWidget {
  final PackNotification n;
  final VoidCallback onTap;

  const _NotificationTile({required this.n, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final unread = n.readAt == null;
    // 2A2's only pack producer type; an unknown server token echoes
    // verbatim (fail-soft, no invented copy — shop tile posture).
    final isQuote = n.type == 'pack_quote_submitted';
    final title = isQuote ? str.packNotifSubmitted : n.type;
    final payload = n.payload;
    final subtitle = [
      ?_text(payload['ref']),
      ?_text(payload['customer']),
      ?_text(payload['contact']),
    ].join(' • ');
    final d = n.createdAt;
    String two(int v) => v.toString().padLeft(2, '0');
    // The unread tint rides ListTile.tileColor (the ColoredBox-wrapper
    // posture hides the Material ink surface — debug assert + real bug).
    return ListTile(
      tileColor: unread ? scheme.primaryContainer : null,
      leading: CircleAvatar(
        backgroundColor: unread
            ? scheme.primary
            : scheme.surfaceContainerHighest,
        child: Icon(
          isQuote ? Icons.receipt_long_outlined : Icons.notifications_outlined,
          size: 20,
          color: unread ? scheme.onPrimary : scheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tt.titleMedium?.copyWith(
          fontWeight: unread ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
      trailing: Text(
        '${two(d.hour)}:${two(d.minute)}',
        style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      onTap: onTap,
    );
  }

  static String? _text(Object? v) {
    final s = v?.toString() ?? '';
    return s.isEmpty ? null : s;
  }
}
