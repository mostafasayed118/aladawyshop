import 'dart:async';

import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/notifications/presentation/pages/notifications_page.dart';

import 'notifications_test_support.dart';

/// NOTIF N-UI gates: the center renders cache-driven day-grouped rows with
/// the unread language, tap = pessimistic markRead + receipt deep link,
/// markAllRead stamps every unread id in one RPC, and the tab AppBar bell
/// carries the LIVE unread badge (realtime tick without polling) and pushes
/// the center.
///
/// ZONE LESSON: the harness is created INSIDE each testWidgets body — a
/// cubit built in setUp (real async zone) registers its drift watch subs in
/// the real zone, and those emissions never flush inside testWidgets'
/// FakeAsync (rows silently never arrive). In-body creation keeps the whole
/// chain in the fake zone; the pumpUntil loop advances the throttled stream
/// timers.
void main() {
  DateTime now() => DateTime(2026, 10, 6, 12);
  int ms(int y, int m, int d, [int hour = 9, int minute = 30]) =>
      DateTime(y, m, d, hour, minute).millisecondsSinceEpoch;

  // addTearDown is LIFO — dispose the cubit BEFORE the db closes.
  (AppDatabase, NotificationsHarness) harness(List<Map<String, dynamic>> rows) {
    final db = AppDatabase(NativeDatabase.memory());
    final h = NotificationsHarness.create(db: db, rows: rows);
    addTearDown(db.close);
    addTearDown(h.dispose);
    return (db, h);
  }

  testWidgets(
    'center: empty cache renders the empty state + way home, no markAllRead',
    (t) async {
      final (_, h) = harness(const []);
      await t.pumpWidget(centerHost(h.cubit, clock: now));
      await t.pump();

      expect(find.text(strTest('ar').shopNotificationsEmpty), findsOneWidget);
      expect(find.text(strTest('ar').commonEmptyCta), findsOneWidget);
      expect(find.text(strTest('ar').shopMarkAllRead), findsNothing);
    },
  );

  testWidgets('center: rows render day-grouped with subtitle pieces + times', (
    t,
  ) async {
    final (_, h) = harness([
      serverRowForTest(
        'n-today',
        createdAt: ms(2026, 10, 6, 9, 15),
        payload: {'quote_id': 'q1', 'ref': 'Q-1', 'total': 242},
      ),
      serverRowForTest(
        'n-yest',
        createdAt: ms(2026, 10, 5, 23),
        readAt: 1,
        payload: {
          'quote_id': 'q2',
          'ref': 'Q-2',
          'total': 1000,
          'customer': 'عميل تجريبي',
        },
      ),
      serverRowForTest(
        'n-old',
        createdAt: ms(2026, 9, 20),
        readAt: 1,
        payload: {'quote_id': 'q3', 'ref': 'Q-3', 'total': 55.5},
      ),
    ]);
    await t.pumpWidget(centerHost(h.cubit, clock: now));
    await pumpUntil(t, find.text(strTest('ar').shopNotifQuoteSubmitted));

    // Day groups: اليوم / أمس / month header — newest first.
    expect(find.text(strTest('ar').historyToday), findsOneWidget);
    expect(find.text(strTest('ar').shopNotifYesterday), findsOneWidget);
    expect(find.text(strTest('ar').monthHeader(2026, 9)), findsOneWidget);
    // Every row is a quote_submitted notification.
    expect(find.text(strTest('ar').shopNotifQuoteSubmitted), findsNWidgets(3));
    // Subtitles: ref • customer? • total (AppCurrency AR digits).
    expect(find.text('Q-1 • ٢٤٢ ج.م'), findsOneWidget);
    expect(find.text('Q-2 • عميل تجريبي • ١٬٠٠٠ ج.م'), findsOneWidget);
    expect(find.text('Q-3 • ٥٥٫٥٠ ج.م'), findsOneWidget);
    // Row times (HH:mm, locale-neutral digits).
    expect(find.text('09:15'), findsOneWidget);
    // markAllRead visible while something is unread.
    expect(find.text(strTest('ar').shopMarkAllRead), findsOneWidget);
  });

  testWidgets(
    'center: tapping an unread row marks it read + deep-links the receipt',
    (t) async {
      final (_, h) = harness([
        serverRowForTest(
          'n1',
          createdAt: ms(2026, 10, 6),
          payload: {'quote_id': 'q9', 'ref': 'Q-9', 'total': 242},
        ),
      ]);
      await t.pumpWidget(centerHost(h.cubit, clock: now));
      await pumpUntil(t, find.text(strTest('ar').shopNotifQuoteSubmitted));

      await t.tap(find.text(strTest('ar').shopNotifQuoteSubmitted));
      await t.pumpAndSettle();

      expect(find.text('RECEIPT-MARKER'), findsOneWidget);
      expect(h.transport.markReadCalls, 1);
      expect(h.transport.lastMarkReadIds, ['n1']);
    },
  );

  testWidgets('center: markAllRead stamps every unread id in ONE receipt', (
    t,
  ) async {
    final (_, h) = harness([
      serverRowForTest('n1', createdAt: ms(2026, 10, 6)),
      serverRowForTest('n2', createdAt: ms(2026, 10, 5), readAt: 1),
      serverRowForTest('n3', createdAt: ms(2026, 9, 20)),
    ]);
    await t.pumpWidget(centerHost(h.cubit, clock: now));
    await pumpUntil(t, find.text(strTest('ar').shopMarkAllRead));

    await t.tap(find.text(strTest('ar').shopMarkAllRead));
    // Pessimistic receipt: RPC first, then the cache stamp drops the unread
    // count to 0 — the button hides itself.
    for (
      var i = 0;
      i < 40 && find.text(strTest('ar').shopMarkAllRead).evaluate().isNotEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 10));
    }

    expect(h.transport.markReadCalls, 1);
    // n2 was already read — unread-only ids, newest-first order.
    expect(h.transport.lastMarkReadIds, ['n1', 'n3']);
    expect(find.text(strTest('ar').shopMarkAllRead), findsNothing);
  });

  testWidgets(
    'bell: badge hidden at zero, live INSERT tick, read UPDATE drop',
    (t) async {
      final (_, h) = harness([
        serverRowForTest('n1', createdAt: ms(2026, 10, 6)),
        serverRowForTest('n2', createdAt: ms(2026, 10, 5), readAt: 1),
      ]);
      await t.pumpWidget(bellHost(h.cubit));
      await t.pump();

      unawaited(h.cubit.load());
      await pumpUntil(t, find.text('1'));
      expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);

      // LIVE: a realtime INSERT ticks the badge without polling.
      h.socket.onChange!(serverRowForTest('n3', createdAt: ms(2026, 10, 6)));
      await pumpUntil(t, find.text('2'));

      // LIVE: a cross-device read receipt drops it back.
      h.socket.onChange!(
        serverRowForTest('n3', createdAt: ms(2026, 10, 6), readAt: 9999),
      );
      await pumpUntil(t, find.text('1'));
    },
  );

  testWidgets('bell: tap pushes the notification center', (t) async {
    final (_, h) = harness(const []);
    await t.pumpWidget(bellHost(h.cubit));
    await t.pump();

    await t.tap(find.byTooltip(strTest('ar').shopNotifications));
    await t.pumpAndSettle();

    expect(find.byType(NotificationsPage), findsOneWidget);
  });
}
