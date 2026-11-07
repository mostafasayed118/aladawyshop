import 'dart:async';

import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'admin_notifications_cubit.dart';

/// The app-bar notifications bell shared by pack and print: the shop bell's
/// badge language via the kit [AdawyNotificationsBell].
///
/// Signed-out mechanism (the cheap one, disclosed): the admin session is
/// memory-only, so the bell's initState fires ONE load() — a null token
/// resolves to signedOut=true and the bell renders NOTHING (no network auth
/// calls, no restore()). The bell appears once an in-memory admin session
/// exists this launch, or on any later host rebuild that re-fires initState.
///
/// Rebuild-isolation: the [BlocBuilder] scopes to the bell only — the page
/// around it never rebuilds on unread ticks (NAV N3 lesson).
class AdminNotificationsBell extends StatefulWidget {
  /// The app's cubit (any subclass of [AdminNotificationsCubit]).
  final AdminNotificationsCubit cubit;
  final String tooltip;

  /// Route hook — the app decides where the center lives.
  final VoidCallback onTap;

  const AdminNotificationsBell({
    super.key,
    required this.cubit,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<AdminNotificationsBell> createState() => _AdminNotificationsBellState();
}

class _AdminNotificationsBellState extends State<AdminNotificationsBell> {
  @override
  void initState() {
    super.initState();
    // Fire-and-forget — the live-read fetch decides badge / badge-less /
    // hidden.
    unawaited(widget.cubit.load());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
      bloc: widget.cubit,
      builder: (context, state) {
        if (state.signedOut) return const SizedBox.shrink();
        return AdawyNotificationsBell(
          unreadCount: state.unreadCount,
          tooltip: widget.tooltip,
          onTap: widget.onTap,
        );
      },
    );
  }
}
