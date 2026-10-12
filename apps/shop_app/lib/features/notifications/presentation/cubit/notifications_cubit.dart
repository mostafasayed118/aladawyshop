import 'dart:async';

import 'package:adawy_core/adawy_core.dart' show AdawyLog;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/database/app_database.dart';
import '../../data/notifications_realtime_service.dart';
import '../../data/notifications_repository.dart';
import 'notifications_state.dart';

export 'notifications_state.dart';

/// NOTIF N-DATA: notifications presentation state. Cache-driven  the
/// constructor subscribes the cache watches (items + unread count tick LIVE
/// as the sync/realtime feed writes the cache), [load] runs the server sync
/// and starts the realtime feed, [markRead] is the pessimistic receipt.
class NotificationsCubit extends Cubit<NotificationsState> {
  final NotificationsRepository repository;
  final NotificationsRealtimeService realtime;

  /// The ShopAuthUid tear-offs  the realtime feed needs BOTH the uid
  /// (client filter) and the member JWT (socket auth).
  final Future<String?> Function() resolveUid;
  final Future<String?> Function() resolveToken;

  StreamSubscription<List<NotificationRow>>? _itemsSub;
  StreamSubscription<int>? _unreadSub;

  // N-FIX-14: the two cache watches fire together on every cache write —
  // two emits (two rebuilds) per write. Each arrival marks its field fresh;
  // the emit flushes ONLY when BOTH are fresh (any notifications-table
  // write always invalidates both watches) — one emission per write. No
  // timers/microtasks: a pending zero-duration timer breaks frozen
  // FakeAsync harnesses, and a microtask window closes before drift's
  // event-queued re-selects both land.
  List<NotificationRow>? _pendingItems;
  int? _pendingUnread;
  bool _itemsFresh = false;
  bool _unreadFresh = false;

  NotificationsCubit({
    required this.repository,
    required this.realtime,
    required this.resolveUid,
    required this.resolveToken,
  }) : super(const NotificationsState()) {
    _itemsSub = repository.watchItems().listen((items) {
      _pendingItems = items;
      _itemsFresh = true;
      _flushIfFresh();
    });
    _unreadSub = repository.watchUnreadCount().listen((n) {
      _pendingUnread = n;
      _unreadFresh = true;
      _flushIfFresh();
    });
  }

  void _flushIfFresh() {
    if (isClosed || !(_itemsFresh && _unreadFresh)) return;
    _itemsFresh = false;
    _unreadFresh = false;
    emit(
      state.copyWith(items: _pendingItems, unreadCount: _pendingUnread),
    );
  }

  /// Boot load: the watches above already emitted whatever the cache holds;
  /// this syncs the server and starts the realtime feed (idempotent per
  /// user). A sync throw flips to failure  the cache keeps its rows and
  /// the page offers a retry.
  Future<void> load() async {
    emit(state.copyWith(status: NotificationsStatus.loading));
    try {
      await repository.syncFromServer();
    } catch (_) {
      if (!isClosed) emit(state.copyWith(status: NotificationsStatus.failure));
      return;
    }
    if (isClosed) return;
    emit(state.copyWith(status: NotificationsStatus.ready));
    await _ensureRealtime();
  }

  /// Re-sync from the server (e.g. a pull-to-refresh path); keeps/repairs
  /// the ready status, or flips to failure on a throw.
  Future<void> refresh() async {
    try {
      await repository.syncFromServer();
    } catch (_) {
      if (!isClosed) emit(state.copyWith(status: NotificationsStatus.failure));
      return;
    }
    if (!isClosed) emit(state.copyWith(status: NotificationsStatus.ready));
  }

  Future<void> _ensureRealtime() async {
    try {
      final uid = await resolveUid();
      final token = await resolveToken();
      if (isClosed) return;
      if (uid == null || uid.isEmpty || token == null || token.isEmpty) {
        return; // signed out / demo gate: fetch-driven only
      }
      await realtime.start(userId: uid, accessToken: token);
    } catch (e) {
      // realtime is best-effort  the badge stays sync-driven when the
      // socket cannot start (offline, auth hiccup). N-FIX-13: the silent
      // posture keeps, with a diagnostic code.
      AdawyLog.warning(
        'code=shop.notif.realtime_start_failed err=${e.runtimeType}',
        context: 'shop.notifications',
      );
    }
  }

  /// PESSIMISTIC receipt (PM decision): the RPC runs first; the cache —
  /// and thus this cubit's watches  updates only on success. A failure is
  /// silent (rows stay unread; the next refresh retries). No optimistic UI.
  Future<void> markRead(List<String> ids) async {
    await repository.markRead(ids);
  }

  @override
  Future<void> close() async {
    await _itemsSub?.cancel();
    await _unreadSub?.cancel();
    await realtime.stop();
    await super.close();
  }
}
