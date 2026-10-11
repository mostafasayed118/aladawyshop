import 'dart:async';

import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/data/notifications_cache.dart';
import 'package:shop_app/features/notifications/data/notifications_realtime_service.dart';
import 'package:shop_app/features/notifications/data/notifications_repository.dart';
import 'package:shop_app/features/notifications/data/notifications_transport.dart';
import 'package:shop_app/features/notifications/presentation/cubit/notifications_cubit.dart';

import 'notifications_test_support.dart'
    show FakeRealtimeSocket, centerHost, strTest;

/// NOTIF N-FIX-7 gates: the empty region keeps rendering the frozen
/// AdawyEmptyState while a sync is in flight (loading no longer masquerades
/// as "no notifications" — a sync glyph affordance), and the empty branch is
/// a real scrollable so pull-to-refresh works before the first row lands.

DateTime now() => DateTime(2026, 10, 6, 12);

/// A fetch that parks on a gate — the ONLY way the one-frame loading window
/// is observable (the support harness's fake resolves instantly).
class _GatedTransport implements NotificationsTransport {
  final fetchGate = Completer<void>();
  int fetchCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String token,
    String? userId,
  }) async {
    fetchCalls++;
    await fetchGate.future;
    return const [];
  }

  @override
  Future<int> markRead({
    required List<String> ids,
    required String token,
  }) async => 2;
}

(AppDatabase, NotificationsCubit, _GatedTransport) gatedHarness() {
  final db = AppDatabase(NativeDatabase.memory());
  final transport = _GatedTransport();
  final cache = NotificationsCache(db);
  final cubit = NotificationsCubit(
    repository: NotificationsRepository(
      transport: transport,
      cache: cache,
      resolveToken: () async => 'jwt-token',
      resolveUid: () async => 'uid-1',
    ),
    realtime: NotificationsRealtimeService(
      socket: FakeRealtimeSocket(),
      cache: cache,
    ),
    resolveUid: () async => 'uid-1',
    resolveToken: () async => 'jwt-token',
  );
  addTearDown(() async {
    await cubit.close();
    await db.close();
  });
  return (db, cubit, transport);
}

void main() {
  testWidgets('empty + loading: empty state renders with the sync affordance', (
    t,
  ) async {
    final (_, cubit, transport) = gatedHarness();
    await t.pumpWidget(centerHost(cubit, clock: now));
    await t.pump(); // the initState load() is parked on the fetch gate

    // The frozen empty-state pin: still rendered during the load.
    expect(find.text(strTest('ar').shopNotificationsEmpty), findsOneWidget);
    expect(find.text(strTest('ar').commonEmptyCta), findsOneWidget);
    // The loading affordance (static glyph — no endless ticker).
    expect(find.byIcon(Icons.sync), findsOneWidget);

    // The sync completes (empty page): ready, affordance gone.
    transport.fetchGate.complete();
    for (
      var i = 0;
      i < 40 && find.byIcon(Icons.sync).evaluate().isNotEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 10));
    }
    expect(find.byIcon(Icons.sync), findsNothing);
    expect(find.text(strTest('ar').shopNotificationsEmpty), findsOneWidget);
  });

  testWidgets('empty: pull-to-refresh re-syncs from the server', (t) async {
    final (_, cubit, transport) = gatedHarness();
    await t.pumpWidget(centerHost(cubit, clock: now));
    await t.pump();
    expect(transport.fetchCalls, 1); // the initState load()

    transport.fetchGate.complete();
    for (
      var i = 0;
      i < 40 && transport.fetchCalls < 1;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 10));
    }

    await t.drag(find.byType(Scrollable).first, const Offset(0, 300));
    for (
      var i = 0;
      i < 40 && transport.fetchCalls < 2;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(transport.fetchCalls, 2); // the pull rode refresh()
  });
}
