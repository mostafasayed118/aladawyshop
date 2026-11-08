import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_notifications/adawy_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/pack_notifications_cubit.dart';

/// NOTIF 2B-2 (pack): the admin notification center, pushed as a TOP-LEVEL
/// route ('/notifications', pack's /admin precedent). The page/state/cubit
/// body is the SHARED [AdminNotificationsPage] (packages/adawy_notifications,
/// 2026-11-06); this wrapper only injects pack's copy + producer token.
class PackNotificationsPage extends StatelessWidget {
  /// Injectable clock — day grouping is calendar-day local; the frozen suite
  /// never injects it, tests may pin it later.
  final DateTime Function()? clock;

  const PackNotificationsPage({super.key, this.clock});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AdminNotificationsPage(
      cubit: context.read<PackNotificationsCubit>(),
      title: str.packNotifications,
      emptyTitle: str.packNotificationsEmpty,
      markAllLabel: str.packMarkAllRead,
      quoteType: 'pack_quote_submitted',
      quoteTitle: str.packNotifSubmitted,
      markAllToast: str.packNotifMarkedAllRead,
      clock: clock,
    );
  }
}
