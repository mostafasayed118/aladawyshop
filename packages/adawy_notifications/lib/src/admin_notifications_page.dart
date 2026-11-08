import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:adawy_core/adawy_core.dart';

import 'admin_notifications_cubit.dart';

/// The admin notification center shared by pack (NOTIF 2B-2) and print
/// (NOTIF 2B-3): a pushed TOP-LEVEL route over the app-level cubit
/// (a get_it lazySingleton shared with the bell). LIVE-READ, no cache —
/// initState fires ONE load(), the pull re-fetches, and the mark-all-read /
/// tap receipts are pessimistic.
///
/// Day-grouped (اليوم / أمس / monthHeader — the history's date language);
/// unread rows use the chat-inbox language (bold title + primaryContainer
/// tint) inside the shared [AdawyNotificationsList].
///
/// App-specific inputs are injected, never branched on inside:
/// [title], [emptyTitle], [markAllLabel], [quoteType] (the producer token
/// that turns a row into the app's "new quote" copy), [quoteTitle] (that
/// copy) and [clock].
class AdminNotificationsPage extends StatefulWidget {
  /// The app's cubit (any subclass of [AdminNotificationsCubit]); passed
  /// explicitly so this widget never guesses a provider type.
  final AdminNotificationsCubit cubit;

  final String title;

  /// The frozen-l10n empty copy. There is NO failure copy in the shared
  /// keys: an offline or malformed fetch surfaces as this same empty state
  /// (the pull-to-refresh is the retry affordance).
  final String emptyTitle;
  final String markAllLabel;

  /// Producer token, e.g. `pack_quote_submitted` / `print_quote_submitted`.
  final String quoteType;

  /// Title rendered for a [quoteType] row (the app's own getter).
  final String quoteTitle;

  /// Confirmation after the mark-all-read receipt lands (TOAST wave).
  final String markAllToast;

  /// Injectable clock — day grouping is calendar-day local; the frozen
  /// suite never injects it, tests may pin it.
  final DateTime Function()? clock;

  const AdminNotificationsPage({
    super.key,
    required this.cubit,
    required this.title,
    required this.emptyTitle,
    required this.markAllLabel,
    required this.quoteType,
    required this.quoteTitle,
    required this.markAllToast,
    this.clock,
  });

  @override
  State<AdminNotificationsPage> createState() => _AdminNotificationsPageState();
}

class _AdminNotificationsPageState extends State<AdminNotificationsPage> {
  @override
  void initState() {
    super.initState();
    // Fire-and-forget — the live-read fetch paints when it lands (no
    // pumpAndSettle anywhere).
    unawaited(widget.cubit.load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AdawyAppBar(
        title: widget.title,
        actions: [
          // markAllRead — visible only while something is unread; the
          // pessimistic receipt stamps every unread id in ONE RPC.
          BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
            bloc: widget.cubit,
            builder: (context, state) {
              if (state.unreadCount <= 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () async {
                  await widget.cubit.markRead([
                    for (final n in state.rows)
                      if (n.readAt == null) n.id,
                  ]);
                  if (!context.mounted) return;
                  // TOAST wave: the receipt is pessimistic — confirm only the
                  // read_at flags that actually flipped.
                  if (widget.cubit.state.unreadCount == 0) {
                    showAppToast(
                      context,
                      widget.markAllToast,
                      tone: AppToastTone.success,
                    );
                  }
                },
                child: Text(widget.markAllLabel),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
        bloc: widget.cubit,
        builder: (context, state) {
          if (state.rows.isEmpty) {
            return AdawyEmptyState(
              title: widget.emptyTitle,
              icon: Icons.notifications_none_rounded,
            );
          }
          return AdawyNotificationsList(
            items: [for (final n in state.rows) _toItem(n, context.str)],
            now: widget.clock ?? DateTime.now,
            onRefresh: widget.cubit.refresh,
            onOpen: _open,
          );
        },
      ),
    );
  }

  /// Row tap: the pessimistic read receipt fires first (fire-and-forget —
  /// the RPC runs before the local flag flips, so the badge only ticks on
  /// success). The payload's quote_id has NO pack/print detail route today,
  /// so the tap intentionally navigates NOWHERE (no invented navigation).
  void _open(BuildContext context, AdawyNotificationItem item) {
    if (!item.read) {
      unawaited(widget.cubit.markRead([item.id]));
    }
  }

  /// KIT-W1 W1 mapping: the pre-kit tile's title/body logic VERBATIM — the
  /// producer title ternary, the payload subtitle join (ref • customer •
  /// contact), the producer leading-icon conditional; createdAt is already a
  /// DateTime (pass-through).
  AdawyNotificationItem _toItem(AdawyNotification n, AppStrings str) {
    final isQuote = n.type == widget.quoteType;
    final title = isQuote ? widget.quoteTitle : n.type;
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

/// The pre-kit tile's null/empty-to-null payload coercion.
String? _text(Object? v) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? null : s;
}
