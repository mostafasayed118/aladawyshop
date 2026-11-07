import 'package:equatable/equatable.dart';

import 'package:adawy_core/adawy_core.dart';

/// The live-read admin inbox lifecycle (pack NOTIF 2B-2 / print NOTIF 2B-3).
///
/// Shared verbatim: both apps carried this enum twice. No cache, no realtime
/// — the state only ever describes ONE fetched page.
enum AdminNotificationsStatus { loading, ready, failure }

/// Anything that can serve the inbox page: the transport adapters in
/// `adawy_core` (`AdawyNotificationsRepository`) satisfy it directly, so an
/// app's repository only needs `implements AdminNotificationsSource` to be
/// usable by [AdminNotificationsCubit].
abstract interface class AdminNotificationsSource {
  /// The signed-in user's rows, newest first. Throws on any failure — the
  /// cubit classifies unauthorized vs generic.
  Future<List<AdawyNotification>> fetch();

  /// PESSIMISTIC read receipt: the RPC runs first; the caller stamps its
  /// local flags only on success. Returns whether the receipt landed.
  Future<bool> markRead(List<String> ids);
}

/// Admin notifications UI state — LIVE-READ, no cache layer (PM-ruled
/// architecture difference from shop/group: no Drift, no realtime stream).
/// `rows` is the fetched page; `unreadCount` is DERIVED client-side (rows
/// whose read_at is null); `signedOut` is the bell's cheap render-nothing
/// signal (no in-memory admin session → no token → nothing to fetch).
class AdminNotificationsState extends Equatable {
  final AdminNotificationsStatus status;
  final List<AdawyNotification> rows;

  /// True when no admin session could be resolved (or died mid-flight — the
  /// console's 401 contract). The bell renders NOTHING in this state.
  final bool signedOut;

  const AdminNotificationsState({
    this.status = AdminNotificationsStatus.loading,
    this.rows = const [],
    this.signedOut = false,
  });

  /// Derived, never stored: unread = read_at is null (rides the fetch).
  int get unreadCount => rows.where((r) => r.readAt == null).length;

  AdminNotificationsState copyWith({
    AdminNotificationsStatus? status,
    List<AdawyNotification>? rows,
    bool? signedOut,
  }) => AdminNotificationsState(
    status: status ?? this.status,
    rows: rows ?? this.rows,
    signedOut: signedOut ?? this.signedOut,
  );

  @override
  List<Object?> get props => [status, rows, signedOut];
}
