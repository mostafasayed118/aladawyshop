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
class NotificationsPage extends StatefulWidget {
  /// Injectable clock  day grouping is calendar-day local; tests pin it
  /// for deterministic groups.
  final DateTime Function()? clock;

  const NotificationsPage({super.key, this.clock});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  /// N-FIX-17: one decode per DISTINCT payload string — rows re-decoded on
  /// every rebuild and twice per tap; the tile build and the tap path share
  /// this memo (same input string, same map).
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
                onPressed: () => context.read<NotificationsCubit>().markRead([
                  for (final n in state.items)
                    if (n.readAt == null) n.id,
                ]),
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
          return _NotificationsList(
            items: state.items,
            now: widget.clock ?? DateTime.now,
            payloadOf: _payloadOf,
            onRefresh: () => context.read<NotificationsCubit>().refresh(),
            onOpen: _open,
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
  /// usable quote_id stays mark-only (fail-soft).
  void _open(BuildContext context, NotificationRow n) {
    final quoteId = _payloadOf(n.payload)['quote_id'];
    if (n.readAt == null) {
      unawaited(context.read<NotificationsCubit>().markRead([n.id]));
    }
    if (quoteId is String && _quoteIdShape.hasMatch(quoteId)) {
      context.push('/home/quotes/$quoteId');
    }
  }
}

/// The payload jsonb-as-text decoded defensively (a malformed payload never
/// throws  N-DATA's entity posture). Only phase-1's producer keys are read.
/// callers memoize through [_NotificationsPageState._payloadOf] (N-FIX-17).
Map<String, dynamic> _decodePayload(String payloadJson) {
  try {
    final decoded = jsonDecode(payloadJson);
    return decoded is Map<String, dynamic> ? decoded : const {};
  } catch (_) {
    return const {};
  }
}

/// One flat descriptor per list row  header or notification. The builder
/// indexes this list (lazy BUILD; only the cheap descriptors are eager —
/// the eager collection-for-in-scrollable lesson).
typedef _Entry = ({String? header, NotificationRow? row});

class _NotificationsList extends StatelessWidget {
  final List<NotificationRow> items;
  final DateTime Function() now;
  final Map<String, dynamic> Function(String payloadJson) payloadOf;
  final Future<void> Function() onRefresh;
  final void Function(BuildContext, NotificationRow) onOpen;

  const _NotificationsList({
    required this.items,
    required this.now,
    required this.payloadOf,
    required this.onRefresh,
    required this.onOpen,
  });

  /// Rows arrive newest-first (cache watch created_at DESC); a calendar-day
  /// boundary opens a new group. Headers: اليوم (historyToday) / أمس /
  /// monthHeader(y, m)  the history's exact date language; createdAt is
  /// epoch-ms (epoch-ms conversion lesson).
  List<_Entry> _entries(AppStrings str) {
    final n = now();
    final todayStart = DateTime(n.year, n.month, n.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final out = <_Entry>[];
    for (final item in items) {
      final d = DateTime.fromMillisecondsSinceEpoch(item.createdAt);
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
        // SHOP-R1: pull-to-refresh rides the honest refresh() (server
        // re-sync; the cache keeps its rows on failure). AlwaysScrollable
        // so a short list still accepts the pull.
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
            return _NotificationTile(
              n: row,
              payload: payloadOf(row.payload),
              onTap: () => onOpen(context, row),
            );
          },
        ),
      ),
    );
  }
}

/// One notification row  chat-inbox unread language: bold title +
/// primaryContainer tint. Subtitle = payload ref + customer + total
/// (formatMoney, L10N-MANDATE). Trailing = HH:mm (locale-neutral
/// western digits  formatQuoteDate's house norm; epoch-ms conversion).
/// AHEM wrap-starvation: every row Text maxLines:1 + ellipsis.
class _NotificationTile extends StatelessWidget {
  final NotificationRow n;

  /// The DECODED payload (memoized by the page — N-FIX-17); the tile never
  /// re-decodes on a rebuild.
  final Map<String, dynamic> payload;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.n,
    required this.payload,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final unread = n.readAt == null;
    // Two quote producer types (quote_submitted, quote_status); an
    // unknown server token echoes verbatim (fail-soft, no invented
    // copy  ConversationTile posture).
    final isQuote =
        n.type == 'quote_submitted' || n.type == 'quote_status';
    final title = switch (n.type) {
      'quote_submitted' => str.shopNotifQuoteSubmitted,
      'quote_status' => str.shopNotifQuoteStatus,
      _ => n.type,
    };
    final total = payload['total'];
    final totalNum = total is num
        ? total
        : total is String
        ? num.tryParse(total)
        : null;
    final subtitle = [
      ?_text(payload['ref']),
      ?_text(payload['customer']),
      if (totalNum != null) '${formatMoney(totalNum)} ${str.egp}',
    ].join(' • ');
    final d = DateTime.fromMillisecondsSinceEpoch(n.createdAt);
    String two(int v) => v.toString().padLeft(2, '0');
    // The unread tint rides ListTile.tileColor (the ColoredBox-wrapper
    // posture hides the Material ink surface  debug assert + real bug).
    final tile = ListTile(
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
    // N-FIX-16 (row half): unread rows announce themselves  the bold title
    // + tint are visual-only, a screen reader heard nothing. Merged
    // semantics folds the label into the row's single accessibility node
    // so it ACCOMPANIES the row content; read rows stay byte-identical
    // (no wrapper).
    if (!unread) return tile;
    return MergeSemantics(
      child: Semantics(label: str.shopNotifUnread, child: tile),
    );
  }

  static String? _text(Object? v) {
    final s = v?.toString() ?? '';
    return s.isEmpty ? null : s;
  }
}
