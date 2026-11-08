import 'dart:async';
import 'dart:convert';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

import '../../../../data/database/app_database.dart';
import '../../../../shared/data/pricing.dart';
import '../cubit/notifications_cubit.dart';

/// NOTIF N-UI: the notification center  a full-screen pushed route
/// (/notifications, top-level so the bottom nav stays behind) reading the
/// app-level [NotificationsCubit] (provided above the router in app.dart —
/// the pushed route lives OUTSIDE the shell subtree, so a shell-level
/// provider could not serve this page; one instance serves both the tab
/// bells and this center).
///
/// Cache-driven like the bell: `items`/`unreadCount` flow from the cubit's
/// cache watches. initState fires ONE silent load()  the first-login
/// catch-up (the app-level boot load() ran pre-login: no token yet →
/// nothing fetched; THIS load syncs with the token and starts the realtime
/// feed) plus the QUOTES-LIFECYCLE R3 on-open refresh precedent.
///
/// Day-grouped (اليوم/أمس/monthHeader  the history's date language);
/// unread rows use the chat-inbox language (bold title + primaryContainer
/// tint); tap = pessimistic markRead + deep link to the quote receipt.
/// KIT-W1 W1: grouping + tiles now ride the shared [AdawyNotificationsList]
///  rows map to [AdawyNotificationItem] at this page's mapping site, and
/// the payload decoding, per-type copy, epoch-ms conversion, mark-read and
/// deep link all stay app-side.
class NotificationsPage extends StatefulWidget {
  /// Injectable clock  day grouping is calendar-day local; tests pin it
  /// for deterministic groups.
  final DateTime Function()? clock;

  const NotificationsPage({super.key, this.clock});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  /// N-FIX-17: one decode per DISTINCT payload string  rows re-decoded on
  /// every rebuild and twice per tap; the mapping site and the tap path
  /// share this memo (same input string, same map).
  final Map<String, Map<String, dynamic>> _payloadCache = {};

  Map<String, dynamic> _payloadOf(String payloadJson) =>
      _payloadCache.putIfAbsent(payloadJson, () => _decodePayload(payloadJson));

  @override
  void initState() {
    super.initState();
    // provider read is initState-safe (no dependency); fire-and-forget —
    // the page paints the cache immediately.
    unawaited(context.read<NotificationsCubit>().load());
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.shopNotifications,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        actions: [
          // markAllRead  visible only while something is unread; the
          // pessimistic receipt stamps every unread id in ONE RPC.
          BlocBuilder<NotificationsCubit, NotificationsState>(
            builder: (context, state) {
              if (state.unreadCount <= 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () async {
                  await context.read<NotificationsCubit>().markRead([
                    for (final n in state.items)
                      if (n.readAt == null) n.id,
                  ]);
                  if (!context.mounted) return;
                  // TOAST wave (2026-11-08): the pessimistic receipt had no
                  // confirmation at all; only claim it when it fully landed.
                  if (context.read<NotificationsCubit>().state.unreadCount ==
                      0) {
                    showAppToast(
                      context,
                      str.notifMarkedAllRead,
                      tone: AppToastTone.success,
                    );
                  }
                },
                child: Text(str.shopMarkAllRead),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            // N-FIX-7 (UX-W3): three-way branch — a failed sync renders the
            // error title + retry (tone: error) instead of masquerading as
            // "no notifications"; empty keeps the frozen AdawyEmptyState
            // pin, loading keeps the sync glyph (a spinner's ticker never
            // settles the frozen harnesses' pumpAndSettle), and the region
            // stays a pull-to-refresh scrollable (the bare empty state used
            // to replace it — offline first-open = a lie + a dead end).
            final loading = state.status == NotificationsStatus.loading;
            final failed = state.status == NotificationsStatus.failure;
            return RefreshIndicator(
              onRefresh: () => context.read<NotificationsCubit>().refresh(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (failed)
                          AdawyEmptyState(
                            title: str.commonErrorTitle,
                            icon: Icons.error_outline_rounded,
                            tone: AdawyEmptyStateTone.error,
                            actionLabel: str.commonRetry,
                            onAction: () =>
                                context.read<NotificationsCubit>().refresh(),
                          )
                        else
                          AdawyEmptyState(
                            title: str.shopNotificationsEmpty,
                            icon: Icons.notifications_none_rounded,
                            actionLabel: str.commonEmptyCta,
                            onAction: () => context.go('/home'),
                          ),
                        if (loading) ...[
                          const SizedBox(height: AppSpacing.lg),
                          Icon(
                            Icons.sync,
                            size: 20,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          // KIT-W1 W1: map the cubit rows into kit items at the mapping
          // site; `rowsById` rides the same snapshot so the tap path keeps
          // the pre-kit build-time row semantics for its payload deep link.
          final rowsById = <String, NotificationRow>{
            for (final n in state.items) n.id: n,
          };
          return AdawyNotificationsList(
            items: [for (final n in state.items) _toItem(n, str)],
            now: widget.clock ?? DateTime.now,
            onRefresh: () => context.read<NotificationsCubit>().refresh(),
            onOpen: (ctx, item) => _open(ctx, item, rowsById[item.id]),
          );
        },
      ),
    );
  }

  /// Deep-link defense-in-depth (N-FIX-8): the payload id is SERVER data
  /// gated only by its JSON type — an id containing `/` or `..` would
  /// compose an arbitrary location. Receipt ids are uuids; anything off that
  /// shape stays mark-only (the unchanged fail-soft branch).
  static final RegExp _quoteIdShape = RegExp(r'^[A-Za-z0-9_-]+$');

  /// Row tap: the pessimistic read receipt fires first (fire-and-forget —
  /// the RPC runs before the cache stamps, so the badge only ticks on
  /// success), then the deep link to the receipt. A payload without a
  /// usable quote_id stays mark-only (fail-soft). KIT-W1 W1: [row] is the
  /// build-time row the tapped kit item was mapped from.
  void _open(
    BuildContext context,
    AdawyNotificationItem item,
    NotificationRow? row,
  ) {
    final quoteId = row == null ? null : _payloadOf(row.payload)['quote_id'];
    if (!item.read) {
      unawaited(context.read<NotificationsCubit>().markRead([item.id]));
    }
    if (quoteId is String && _quoteIdShape.hasMatch(quoteId)) {
      context.push('/home/quotes/$quoteId');
    }
  }

  /// KIT-W1 W1 mapping: the pre-kit tile's title/body logic VERBATIM — the
  /// per-type title switch, the payload subtitle join (ref • customer •
  /// total, formatMoney + egp), the producer leading-icon conditional and
  /// the epoch-ms conversion (the conversion lesson: it stays at the
  /// mapping site).
  AdawyNotificationItem _toItem(NotificationRow n, AppStrings str) {
    final payload = _payloadOf(n.payload);
    final total = payload['total'];
    final totalNum = total is num
        ? total
        : total is String
        ? num.tryParse(total)
        : null;
    final isQuote = n.type == 'quote_submitted' || n.type == 'quote_status';
    final title = switch (n.type) {
      'quote_submitted' => str.shopNotifQuoteSubmitted,
      'quote_status' => str.shopNotifQuoteStatus,
      _ => n.type,
    };
    final body = [
      ?_text(payload['ref']),
      ?_text(payload['customer']),
      if (totalNum != null) '${formatMoney(totalNum)} ${str.egp}',
    ].join(' • ');
    return AdawyNotificationItem(
      id: n.id,
      title: title,
      body: body,
      createdAt: DateTime.fromMillisecondsSinceEpoch(n.createdAt),
      read: n.readAt != null,
      icon: isQuote ? Icons.receipt_long_outlined : null,
    );
  }
}

/// The payload jsonb-as-text decoded defensively (a malformed payload never
/// throws  N-DATA's entity posture). Only phase-1's producer keys are read.
/// Callers memoize through [_NotificationsPageState._payloadOf] (N-FIX-17).
Map<String, dynamic> _decodePayload(String payloadJson) {
  try {
    final decoded = jsonDecode(payloadJson);
    return decoded is Map<String, dynamic> ? decoded : const {};
  } catch (_) {
    return const {};
  }
}

/// The pre-kit tile's null/empty-to-null payload coercion (KIT-W1 W1:
/// moved to the mapping site verbatim).
String? _text(Object? v) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? null : s;
}
