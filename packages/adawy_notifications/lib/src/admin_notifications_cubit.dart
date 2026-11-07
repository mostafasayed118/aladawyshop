import 'package:flutter_bloc/flutter_bloc.dart';

import 'admin_notifications_state.dart';

export 'admin_notifications_state.dart';

/// Drives the live-read admin inbox (pack NOTIF 2B-2 / print NOTIF 2B-3,
/// shared 2026-11-06). No cache watches, no realtime feed — [load] runs on
/// open, pull-to-refresh re-runs it, and [markRead] is the PESSIMISTIC
/// receipt (RPC first, local flag flip on success; shop's repository shape,
/// but the state lives here, no Drift).
///
/// The app supplies its own unauthorized classification ([isUnauthorized])
/// so this package never imports an app's admin exception type.
class AdminNotificationsCubit extends Cubit<AdminNotificationsState> {
  final AdminNotificationsSource repository;

  /// True when [error] means "no live admin session" (an app-specific 401
  /// type). A match lands the signed-out posture, NOT the failure state.
  final bool Function(Object error) isUnauthorized;

  AdminNotificationsCubit({
    required this.repository,
    required this.isUnauthorized,
  }) : super(const AdminNotificationsState());

  /// Open-path load: flips to loading, fetches, lands ready/failure. A dead
  /// or absent admin session (null token / 401) is NOT a failure — it is the
  /// signed-out posture the bell hides on.
  Future<void> load() async {
    emit(state.copyWith(status: AdminNotificationsStatus.loading));
    await _fetch();
  }

  /// Pull-to-refresh path: the RefreshIndicator owns the spinner, so the
  /// status does NOT flip to loading (the list stays stable mid-pull).
  Future<void> refresh() => _fetch();

  Future<void> _fetch() async {
    try {
      final rows = await repository.fetch();
      if (isClosed) return;
      emit(
        AdminNotificationsState(
          status: AdminNotificationsStatus.ready,
          rows: rows,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      if (isUnauthorized(e)) {
        emit(
          const AdminNotificationsState(
            status: AdminNotificationsStatus.ready,
            signedOut: true,
          ),
        );
        return;
      }
      // Offline / malformed body: keep whatever rows the last successful
      // fetch left (shop's cache-keeps-rows posture, stateless edition)
      // and surface the failure status.
      emit(state.copyWith(status: AdminNotificationsStatus.failure));
    }
  }

  /// PESSIMISTIC receipt (PM decision, shop mirror): the RPC runs first; the
  /// local read_at flags flip only on success. A failure is silent — rows
  /// stay unread and the next refresh retries. No optimistic UI.
  Future<void> markRead(List<String> ids) async {
    if (ids.isEmpty) return;
    final ok = await repository.markRead(ids);
    if (!ok || isClosed) return;
    final now = DateTime.now();
    final idSet = ids.toSet();
    emit(
      state.copyWith(
        rows: [
          for (final r in state.rows)
            if (idSet.contains(r.id) && r.readAt == null)
              r.copyWith(readAt: now)
            else
              r,
        ],
      ),
    );
  }
}
