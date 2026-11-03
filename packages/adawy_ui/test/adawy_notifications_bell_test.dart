import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// KIT-P1 W2: the shared notifications bell contract — bloc-free (count,
/// tooltip, tap in), badge radius and liveRegion passthrough, 48x48 touch
/// target. The badge branch must add NO semantics node when liveRegion is
/// false (pre-kit pack/print posture stays byte-identical).
void main() {
  Widget host(Widget child) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      appBar: AppBar(actions: [child]),
      body: const SizedBox.shrink(),
    ),
  );

  testWidgets('read state: outline icon, no badge, no live region', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AdawyNotificationsBell(
          unreadCount: 0,
          tooltip: 'Notifications',
          onTap: () {},
        ),
      ),
    );
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    expect(find.byType(AdawyNavBadge), findsNothing);
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .any((s) => s.properties.liveRegion ?? false),
      isFalse,
    );
  });

  testWidgets('unread state: badge with count, tooltip resolves, tap fires', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        AdawyNotificationsBell(
          unreadCount: 3,
          tooltip: 'Notifications',
          onTap: () => taps++,
        ),
      ),
    );
    expect(find.byType(AdawyNavBadge), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_rounded), findsNothing);
    expect(find.byTooltip('Notifications'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications'));
    expect(taps, 1);
  });

  testWidgets('unread badge rides a liveRegion semantics node by default', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        AdawyNotificationsBell(
          unreadCount: 3,
          tooltip: 'Notifications',
          onTap: () {},
        ),
      ),
    );
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .any((s) => s.properties.liveRegion ?? false),
      isTrue,
    );
    // The count announces with the localized phrase (AdawyNavBadge label).
    expect(
      find.bySemanticsLabel(AppStrings('ar').unreadCount(3)),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('liveRegion=false keeps the tree free of live regions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        AdawyNotificationsBell(
          unreadCount: 3,
          tooltip: 'Notifications',
          onTap: () {},
          liveRegion: false,
        ),
      ),
    );
    expect(find.byType(AdawyNavBadge), findsOneWidget);
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .any((s) => s.properties.liveRegion ?? false),
      isFalse,
    );
    handle.dispose();
  });

  testWidgets('badgeBorderRadius passes through to the badge', (tester) async {
    await tester.pumpWidget(
      host(
        AdawyNotificationsBell(
          unreadCount: 3,
          tooltip: 'Notifications',
          onTap: () {},
          badgeBorderRadius: BorderRadius.zero,
        ),
      ),
    );
    expect(
      tester.widget<AdawyNavBadge>(find.byType(AdawyNavBadge)).borderRadius,
      BorderRadius.zero,
    );
  });

  testWidgets('touch target is at least 48x48', (tester) async {
    await tester.pumpWidget(
      host(
        AdawyNotificationsBell(
          unreadCount: 0,
          tooltip: 'Notifications',
          onTap: () {},
        ),
      ),
    );
    final size = tester.getSize(find.byType(IconButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
