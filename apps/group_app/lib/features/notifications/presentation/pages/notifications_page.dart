import 'dart:async';
import 'dart:convert';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../chat/data/chat_database.dart';
import '../cubit/notifications_cubit.dart';

/// NOTIF 2B-1: the notification center  a full-screen pushed route
/// (/notifications, top-level so the bottom nav stays behind) reading the
/// app-level [NotificationsCubit] (provided above the router in app.dart —
/// the pushed route lives OUTSIDE the shell subtree, so a shell-level
/// provider could not serve this page; one instance serves both the tab
/// bells and this center).
///
/// Cache-driven like the bell: `items`/`unreadCount` flow from the cubit's
/// cache watches. initState fires ONE silent load()  the first-login
/// catch-up (the app-level boot load() ran signed-out: no token yet →
/// nothing fetched; THIS load syncs with the token and starts the realtime
/// feed).
///
/// Day-grouped (اليوم/أمس/monthHeader  the history's date language);
/// unread rows use the chat-inbox language (bold title + primaryContainer
/// tint); tap = pessimistic markRead + deep link to the chat thread.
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
        title: str.groupNotifications,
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
                child: Text(str.groupMarkAllRead),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return AdawyEmptyState(
              title: str.groupNotificationsEmpty,
              icon: Icons.notifications_none_rounded,
              actionLabel: str.commonEmptyCta,
              onAction: () => context.go('/home'),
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

  /// Row tap: the pessimistic read receipt fires first (fire-and-forget —
  /// the RPC runs before the cache stamps, so the badge only ticks on
  /// success), then the deep link to the chat thread. A payload without a
  /// usable conversation_id stays mark-only (fail-soft). KIT-W1 W1: [row]
  /// is the build-time row the tapped kit item was mapped from.
  void _open(
    BuildContext context,
    AdawyNotificationItem item,
    NotificationRow? row,
  ) {
    final conversationId = row == null
        ? null
        : _payloadOf(row.payload)['conversation_id'];
    if (!item.read) {
      unawaited(context.read<NotificationsCubit>().markRead([item.id]));
    }
    if (conversationId is String && conversationId.isNotEmpty) {
      context.push('/chat/thread/$conversationId');
    }
  }

  /// KIT-W1 W1 mapping: the pre-kit tile's title/body logic VERBATIM — the
  /// producer title ternary, the sender_name subtitle join, the producer
  /// leading-icon conditional and the epoch-ms conversion (the conversion
  /// lesson: it stays at the mapping site).
  AdawyNotificationItem _toItem(NotificationRow n, AppStrings str) {
    final payload = _payloadOf(n.payload);
    final isChat = n.type == 'chat_message';
    final title = isChat ? str.groupNotifChatMessage : n.type;
    final body = [?_text(payload['sender_name'])].join(' • ');
    return AdawyNotificationItem(
      id: n.id,
      title: title,
      body: body,
      createdAt: DateTime.fromMillisecondsSinceEpoch(n.createdAt),
      read: n.readAt != null,
      icon: isChat ? Icons.chat_bubble_outline_rounded : null,
    );
  }
}

/// The payload jsonb-as-text decoded defensively (a malformed payload never
/// throws  the entity's defensive posture). Only the producers' keys are
/// read (chat_message: conversation_id/sender_name/sender_role).
Map<String, dynamic> _payloadOf(String payloadJson) {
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
