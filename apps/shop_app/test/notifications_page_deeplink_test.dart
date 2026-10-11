import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';

import 'notifications_test_support.dart';

/// NOTIF N-FIX-8 gates: the deep link composes `/home/quotes/$quoteId` from
/// a SERVER payload value — an id with path tricks (`..`, `/`) must stay
/// mark-only (fail-soft), while a well-shaped id still rides the receipt
/// route.
void main() {
  DateTime now() => DateTime(2026, 10, 6, 12);
  int ms(int y, int m, int d) => DateTime(y, m, d, 9, 30).millisecondsSinceEpoch;

  (AppDatabase, NotificationsHarness) harness(Map<String, dynamic> payload) {
    final db = AppDatabase(NativeDatabase.memory());
    final h = NotificationsHarness.create(
      db: db,
      rows: [
        serverRowForTest(
          'n1',
          createdAt: ms(2026, 10, 6),
          payload: payload,
        ),
      ],
    );
    addTearDown(db.close);
    addTearDown(h.dispose);
    return (db, h);
  }

  Future<void> tapRow(WidgetTester t, NotificationsHarness h) async {
    await t.pumpWidget(centerHost(h.cubit, clock: now));
    await pumpUntil(t, find.text(strTest('ar').shopNotifQuoteSubmitted));
    await t.tap(find.text(strTest('ar').shopNotifQuoteSubmitted));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('quote_id with path tricks stays mark-only, never navigates', (
    t,
  ) async {
    for (final bad in const ['../home', 'a/b', 'q9/x', '..']) {
      final (_, h) = harness({'quote_id': bad, 'ref': 'Q-1', 'total': 242});
      await tapRow(t, h);

      // The receipt ran (pessimistic stamp), but NO navigation happened.
      expect(h.transport.markReadCalls, 1, reason: 'payload quote_id: $bad');
      expect(find.text('RECEIPT-MARKER'), findsNothing, reason: 'payload quote_id: $bad');
    }
  });

  testWidgets('well-shaped quote_id still deep-links the receipt', (t) async {
    final (_, h) = harness({'quote_id': 'q9', 'ref': 'Q-9', 'total': 242});
    await tapRow(t, h);

    expect(find.text('RECEIPT-MARKER'), findsOneWidget);
    expect(h.transport.markReadCalls, 1);
  });
}
