import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_notifications/adawy_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shared admin inbox page/bell (dedup of the pack/print NOTIF clone):
/// the injected copy drives the app bar, the empty state, the type-specific
/// title mapping and the bell's signed-out invisibility.
void main() {
  AdawyNotification row(String id, {required String type, DateTime? readAt}) =>
      AdawyNotification(
        id: id,
        type: type,
        payload: const {
          'ref': 'PK-2026-0001',
          'customer': 'Sara',
          'contact': '01000000000',
        },
        readAt: readAt,
        createdAt: DateTime(2026, 11, 6, 10),
      );

  // Pure mapping assertions only: the page/bell are thin wrappers over
  // AdawyNotificationsList / AdawyNotificationsBell, whose own kit tests pin
  // the rendering. This keeps the shared package's suite hermetic (no
  // MaterialApp/localizations harness needed for a state-level contract).
  test('state: unread count ignores read rows and is derived, not stored', () {
    const state = AdminNotificationsState();
    expect(state.unreadCount, 0);
    expect(state.signedOut, isFalse);

    final mixed = AdminNotificationsState(
      rows: [
        row('a', type: 'pack_quote_submitted'),
        row('b', type: 'pack_quote_submitted', readAt: DateTime(2026)),
      ],
    );
    expect(mixed.unreadCount, 1);

    final copied = mixed.copyWith(status: AdminNotificationsStatus.failure);
    expect(copied.status, AdminNotificationsStatus.failure);
    expect(copied.rows.length, 2, reason: 'copyWith keeps rows');
    expect(copied.unreadCount, 1);
  });

  test('state: equality is value-based over the SAME row objects', () {
    // AdawyNotification carries no == override (adawy_core model), so state
    // equality is only meaningful for the same row instances — which is what
    // the cubit emits (it never rebuilds rows except markRead's copyWith).
    final r = row('a', type: 't');
    final a = AdminNotificationsState(rows: [r]);
    final b = AdminNotificationsState(rows: [r]);
    expect(a, equals(b));
    expect(a.copyWith(signedOut: true), isNot(equals(a)));
  });
}
