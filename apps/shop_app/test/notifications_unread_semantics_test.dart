import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';

import 'notifications_test_support.dart';

/// L10N-GRANT-1 / N-FIX-16 (row half): unread notification rows expose the
/// `shopNotifUnread` label to screen readers  merged into the row's single
/// accessibility node so the label ACCOMPANIES the row content (the bold
/// title + primaryContainer tint alone are visual-only). Read rows carry
/// no unread label  they stay byte-identical to the pre-grant row.
///
/// ZONE LESSON (frozen notifications_ui_test.dart): the harness is created
/// INSIDE each testWidgets body (drift watch subs must live in the fake
/// zone); pumpUntil advances the throttled stream timers.
void main() {
  DateTime now() => DateTime(2026, 10, 6, 12);
  int ms(int y, int m, int d, [int hour = 9, int minute = 30]) =>
      DateTime(y, m, d, hour, minute).millisecondsSinceEpoch;

  // addTearDown is LIFO  dispose the cubit BEFORE the db closes.
  (AppDatabase, NotificationsHarness) harness(List<Map<String, dynamic>> rows) {
    final db = AppDatabase(NativeDatabase.memory());
    final h = NotificationsHarness.create(db: db, rows: rows);
    addTearDown(db.close);
    addTearDown(h.dispose);
    return (db, h);
  }

  testWidgets('unread row: shopNotifUnread rides the row semantics node', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final (_, h) = harness([
      serverRowForTest(
        'n1',
        createdAt: ms(2026, 10, 6),
        payload: {'quote_id': 'q1', 'ref': 'Q-1', 'total': 242},
      ),
    ]);
    await t.pumpWidget(centerHost(h.cubit, clock: now));
    await pumpUntil(t, find.text(strTest('ar').shopNotifQuoteSubmitted));

    final node = t.getSemantics(
      find.text(strTest('ar').shopNotifQuoteSubmitted),
    );
    expect(node.label, contains(strTest('ar').shopNotifUnread));
    // The label ACCOMPANIES the content: the row title text is part of the
    // SAME node's data.
    expect(node.label, contains(strTest('ar').shopNotifQuoteSubmitted));
    handle.dispose();
  });

  testWidgets('read row: no unread label on the row semantics node', (t) async {
    final handle = t.ensureSemantics();
    final (_, h) = harness([
      serverRowForTest(
        'n1',
        createdAt: ms(2026, 10, 6),
        readAt: 1,
        payload: {'quote_id': 'q1', 'ref': 'Q-1', 'total': 242},
      ),
    ]);
    await t.pumpWidget(centerHost(h.cubit, clock: now));
    await pumpUntil(t, find.text(strTest('ar').shopNotifQuoteSubmitted));

    final node = t.getSemantics(
      find.text(strTest('ar').shopNotifQuoteSubmitted),
    );
    expect(node.label, isNot(contains(strTest('ar').shopNotifUnread)));
    handle.dispose();
  });
}
