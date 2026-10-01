import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/app.dart';
import 'package:group_app/injection.dart';

/// G2 smoke gates (pack phase-6 pattern): a full 3-tab sweep in EN
/// (string-leak + overflow check) and a dark-mode sweep (theme
/// completeness). Overflow exceptions fail the test automatically; every
/// screen is pumped at a phone-sized surface. TEST LESSONS applied
/// (AGENTS §2): tall phone viewport, never pumpAndSettle, double-pump
/// every animated transition, scope tab-label finders to the NavigationBar
/// (labels are duplicated as page headings), GroupApp needs initDI() since
/// the G2 pages pull cubits from GetIt.
void main() {
  setUpAll(() async {
    await initDI();
  });

  Future<void> sweepTabs(WidgetTester tester, AppStrings str) async {
    Finder navLabel(String label) => find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        );
    for (final nav in [
      str.groupNavHome,
      str.groupNavCompanies,
      str.groupNavChat,
    ]) {
      await tester.tap(navLabel(nav));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull,
          reason: 'overflow on tab "$nav"');
    }
  }

  testWidgets('EN smoke: all 3 tabs render, no overflow', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GroupApp());
    // Hero tween (500ms) + stats count-up (1600ms) + content load.
    await tester.pump(const Duration(milliseconds: 1800));

    // Flip to English (app-bar toggle; AR is the default).
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final str = AppStrings('en');
    // Home hero renders the group brand from the bundled content.
    expect(find.text('Adawy Group'), findsWidgets);
    expect(find.text(str.groupStatsSection), findsOneWidget);

    await sweepTabs(tester, str);

    // Ended on Chat: the coming-soon placeholder is on screen.
    expect(find.text(str.groupComingSoon), findsOneWidget);
  });

  testWidgets('dark smoke: theme cycle reaches dark and all tabs render',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 1800));

    // Cycle system -> light -> dark (the app-bar theme icon).
    await tester.tap(find.byIcon(Icons.brightness_auto_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.light_mode_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    final scaffold = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(scaffold).brightness, Brightness.dark);

    await sweepTabs(tester, AppStrings('ar'));
    expect(find.text(AppStrings('ar').groupComingSoon), findsOneWidget);
  });
}
