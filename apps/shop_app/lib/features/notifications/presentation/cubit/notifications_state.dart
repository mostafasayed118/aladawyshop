import 'package:equatable/equatable.dart';

import '../../../../data/database/app_database.dart';

/// NOTIF N-DATA: notifications UI state  cache-driven. `items` and
/// `unreadCount` flow from the cache watches (live: the realtime feed
/// upserts the cache and these tick without polling); `status` tracks the
/// sync lifecycle only.
enum NotificationsStatus { loading, ready, failure }

class NotificationsState extends Equatable {
  final NotificationsStatus status;
  final int unreadCount;
  final List<NotificationRow> items;

  const NotificationsState({
    this.status = NotificationsStatus.loading,
    this.unreadCount = 0,
    this.items = const [],
  });

  NotificationsState copyWith({
    NotificationsStatus? status,
    int? unreadCount,
    List<NotificationRow>? items,
  }) => NotificationsState(
    status: status ?? this.status,
    unreadCount: unreadCount ?? this.unreadCount,
    items: items ?? this.items,
  );

  @override
  List<Object?> get props => [status, unreadCount, items];
}
