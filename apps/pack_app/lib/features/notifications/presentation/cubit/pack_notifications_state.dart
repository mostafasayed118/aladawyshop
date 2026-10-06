import 'package:equatable/equatable.dart';

import '../../data/pack_notification.dart';

/// NOTIF 2B-2: pack notifications UI state — LIVE-READ, no cache layer
/// (PM-ruled architecture difference from shop/group: no Drift, no
/// realtime stream). `rows` is the fetched page; `unreadCount` is DERIVED
/// client-side (rows whose read_at is null); `status` tracks the load
/// lifecycle; `signedOut` is the bell's cheap render-nothing signal
/// (no in-memory admin session → no token → nothing to fetch).
enum PackNotificationsStatus { loading, ready, failure }

class PackNotificationsState extends Equatable {
  final PackNotificationsStatus status;
  final List<PackNotification> rows;

  /// True when no admin session could be resolved (or died mid-flight —
  /// the console's 401 contract). The bell renders NOTHING in this state.
  final bool signedOut;

  const PackNotificationsState({
    this.status = PackNotificationsStatus.loading,
    this.rows = const [],
    this.signedOut = false,
  });

  /// Derived, never stored: unread = read_at is null (rides the fetch).
  int get unreadCount => rows.where((r) => r.readAt == null).length;

  PackNotificationsState copyWith({
    PackNotificationsStatus? status,
    List<PackNotification>? rows,
    bool? signedOut,
  }) => PackNotificationsState(
    status: status ?? this.status,
    rows: rows ?? this.rows,
    signedOut: signedOut ?? this.signedOut,
  );

  @override
  List<Object?> get props => [status, rows, signedOut];
}
