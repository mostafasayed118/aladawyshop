import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_notifications/adawy_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/pack_notifications_cubit.dart';

/// NOTIF 2B-2 (pack): the app-bar notifications bell. Body is the SHARED
/// [AdminNotificationsBell] (packages/adawy_notifications, 2026-11-06); this
/// wrapper injects pack's tooltip copy + the top-level /notifications route.
class PackNotificationsBell extends StatelessWidget {
  const PackNotificationsBell({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminNotificationsBell(
      cubit: context.read<PackNotificationsCubit>(),
      tooltip: context.str.packNotifications,
      onTap: () => context.push('/notifications'),
    );
  }
}
