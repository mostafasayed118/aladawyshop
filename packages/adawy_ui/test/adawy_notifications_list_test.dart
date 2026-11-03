import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// KIT-W1 W1: the shared notifications list contract  calendar-day grouping
/// with the history's date language, the chat-inbox unread language
/// (primaryContainer tint + w800 title + merged unread semantics), the
/// optional per-type glyph (fallback bell when null), HH:mm trailing time,
/// pull-to-refresh, onOpen carry-back, and the empty-list-renders-nothing
/// ruling (pages keep their own empty states).
void main() {
  DateTime now() => DateTime(2026, 10, 6, 12);

  AdawyNotificationItem item(
    String id, {
    required DateTime at,
    bool read = false,
    String? title,
    IconData? icon,
  }) => AdawyNotificationItem(
    id: id,
    title: title ?? 'title-$id',
    body: 'body-$id',
    createdAt: at,
    read: read,
    icon: icon,
  );

  Widget host({
    required List<AdawyNotificationItem> items,
    Future<void> Function()? onRefresh,
    void Function(BuildContext, AdawyNotificationItem)? onOpen,
  }) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: AdawyNotificationsList(
        items: items,
        now: now,
        onRefresh: onRefresh ?? () async {},
        onOpen: onOpen ?? (_, _) {},
      ),
    ),
  );

  testWidgets(
    'day-grouped headers: اليوم / أمس / month, newest first + HH:mm',
    (tester) async {
      await tester.pumpWidget(
        host(
          items: [
            item('n1', at: DateTime(2026, 10, 6, 9, 15)),
            item('n2', at: DateTime(2026, 10, 5, 23)),
            item('n3', at: DateTime(2026, 9, 20)),
          ],
        ),
      );
      final str = AppStrings('ar');
      expect(find.byType(ListTile), findsNWidgets(3));
      expect(find.text(str.historyToday), findsOneWidget);
      expect(find.text(str.shopNotifYesterday), findsOneWidget);
      expect(find.text(str.monthHeader(2026, 9)), findsOneWidget);
      // Trailing HH:mm (locale-neutral western digits) on every row.
      expect(find.text('09:15'), findsOneWidget);
      expect(find.text('23:00'), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
    },
  );

  testWidgets('unread: primaryContainer tile + w800 title + shared glyph', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        items: [
          item('n1', at: DateTime(2026, 10, 6, 9)),
          item('n2', at: DateTime(2026, 10, 6, 8), read: true),
        ],
      ),
    );
    final scheme = Theme.of(
      tester.element(find.byType(AdawyNotificationsList)),
    ).colorScheme;
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect(tiles, hasLength(2));
    expect(tiles[0].tileColor, scheme.primaryContainer);
    expect(tiles[1].tileColor, isNull);
    expect(
      tester.widget<Text>(find.text('title-n1')).style?.fontWeight,
      FontWeight.w800,
    );
    expect(
      tester.widget<Text>(find.text('title-n2')).style?.fontWeight,
      FontWeight.w500,
    );
    // KIT-W1: one shared avatar glyph for every row.
    expect(find.byIcon(Icons.notifications_outlined), findsNWidgets(2));
  });

  testWidgets('item.icon overrides the default glyph; null keeps the bell', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        items: [
          item(
            'n1',
            at: DateTime(2026, 10, 6, 9),
            icon: Icons.receipt_long_outlined,
          ),
          item('n2', at: DateTime(2026, 10, 6, 8), read: true),
        ],
      ),
    );
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
  });

  testWidgets('pull-to-refresh fires onRefresh', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        items: [item('n1', at: DateTime(2026, 10, 6, 9))],
        onRefresh: () async => calls++,
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    for (var i = 0; i < 40 && calls == 0; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(calls, 1);
    // Settle the indicator's retract animation before teardown.
    await tester.pumpAndSettle();
  });

  testWidgets('tap hands the tapped item to onOpen', (tester) async {
    AdawyNotificationItem? opened;
    await tester.pumpWidget(
      host(
        items: [
          item('n1', at: DateTime(2026, 10, 6, 9)),
          item('n2', at: DateTime(2026, 10, 6, 8), read: true),
        ],
        onOpen: (_, it) => opened = it,
      ),
    );
    await tester.tap(find.text('title-n2'));
    await tester.pump();
    expect(opened?.id, 'n2');
    expect(opened?.title, 'title-n2');
  });

  testWidgets('empty list renders zero rows', (tester) async {
    await tester.pumpWidget(host(items: const []));
    final str = AppStrings('ar');
    expect(find.byType(ListTile), findsNothing);
    expect(find.text(str.historyToday), findsNothing);
    expect(find.text(str.shopNotifYesterday), findsNothing);
  });

  testWidgets('unread row merges the unread label into its semantics node', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        items: [
          item('n1', at: DateTime(2026, 10, 6, 9)),
          item('n2', at: DateTime(2026, 10, 6, 8), read: true),
        ],
      ),
    );
    final str = AppStrings('ar');
    final unreadNode = tester.getSemantics(find.text('title-n1'));
    expect(unreadNode.label, contains(str.shopNotifUnread));
    expect(unreadNode.label, contains('title-n1'));
    final readNode = tester.getSemantics(find.text('title-n2'));
    expect(readNode.label, isNot(contains(str.shopNotifUnread)));
    handle.dispose();
  });
}
