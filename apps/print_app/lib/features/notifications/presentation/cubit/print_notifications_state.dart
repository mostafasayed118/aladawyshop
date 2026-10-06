import 'package:equatable/equatable.dart';

import '../../data/print_notification.dart';

/// NOTIF 2B-3: print notifications UI state — LIVE-READ, no cache layer
/// (PM-ruled architecture, same as pack's 2B-2: no Drift, no realtime
/// stream). `rows` is the fetched page; `unreadCount` is DERIVED
/// client-side (rows whose read_at is null); `status` tracks the load
/// lifecycle; `signedOut` is the bell's cheap render-nothing signal
/// (no in-memory admin session → no token → nothing to fetch).
enum PrintNotificationsStatus { loading, ready, failure }

class PrintNotificationsState extends Equatable {
  final PrintNotificationsStatus status;
  final List<PrintNotification> rows;

  /// True when no admin session could be resolved (or died mid-flight —
  /// the console's 401 contract). The bell renders NOTHING in this state.
  final bool signedOut;

  const PrintNotificationsState({
    this.status = PrintNotificationsStatus.loading,
    this.rows = const [],
    this.signedOut = false,
  });

  /// Derived, never stored: unread = read_at is null (rides the fetch).
  int get unreadCount => rows.where((r) => r.readAt == null).length;

  PrintNotificationsState copyWith({
    PrintNotificationsStatus? status,
    List<PrintNotification>? rows,
    bool? signedOut,
  }) => PrintNotificationsState(
    status: status ?? this.status,
    rows: rows ?? this.rows,
    signedOut: signedOut ?? this.signedOut,
  );

  @override
  List<Object?> get props => [status, rows, signedOut];
}
