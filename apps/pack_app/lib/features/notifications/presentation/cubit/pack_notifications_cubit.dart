import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../admin/data/pack_admin_repository.dart';
import '../../data/pack_notifications_repository.dart';
import 'pack_notifications_state.dart';

export 'pack_notifications_state.dart';

/// NOTIF 2B-2: drives the live-read admin inbox. No cache watches, no
/// realtime feed (pack's architecture difference from shop/group) —
/// [load] runs on open, pull-to-refresh re-runs it, and [markRead] is the
/// PESSIMISTIC receipt (RPC first, local flag flip on success  shop's
/// repository shape, but the state lives HERE, no Drift).
class PackNotificationsCubit extends Cubit<PackNotificationsState> {
  final PackNotificationsRepository repository;

  PackNotificationsCubit({required this.repository})
    : super(const PackNotificationsState());

  /// Open-path load: flips to loading, fetches, lands ready/failure. A
  /// dead or absent admin session (null token / 401) is NOT a failure —
  /// it is the signed-out posture the bell hides on.
  Future<void> load() async {
    emit(state.copyWith(status: PackNotificationsStatus.loading));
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
        PackNotificationsState(
          status: PackNotificationsStatus.ready,
          rows: rows,
        ),
      );
    } on PackAdminUnauthorized {
      if (isClosed) return;
      emit(
        const PackNotificationsState(
          status: PackNotificationsStatus.ready,
          signedOut: true,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      // Offline / malformed body: keep whatever rows the last successful
      // fetch left (shop's cache-keeps-rows posture, stateless edition)
      // and surface the failure status.
      emit(
        state.copyWith(status: PackNotificationsStatus.failure),
      );
    }
  }

  /// PESSIMISTIC receipt (PM decision, shop mirror): the RPC runs first;
  /// the local read_at flags flip only on success. A failure is silent —
  /// rows stay unread and the next refresh retries. No optimistic UI.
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
