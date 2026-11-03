import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';

/// Smoke: the shell boots, the four tabs sweep clean in AR, then the demo
/// controls cycle EN + dark with no overflow exceptions (pack phase-6
/// smoke shape). No pumpAndSettle  animated sections keep tickers alive;
/// fixed-duration pumps only.
void main() {
  testWidgets('tab sweep in AR (4 tabs)', (tester) async {
    await tester.pumpWidget(const PrintApp());
    await tester.pump(const Duration(milliseconds: 500));
    final str = AppStrings('ar');

    expect(find.text(str.printHomeHeroTitle), findsOneWidget);

    await tester.tap(find.byIcon(Icons.print_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(str.printSearchHint), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    // PRINT-WIZARD: the wizard is live  step one shows, not the old
    // placeholder copy (printBuilderSoon was deleted in ZD-1, 2026-10-14).
    expect(find.text(str.printStepPaper), findsOneWidget);
    expect(find.text('01'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.info_outline_rounded).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(str.printAboutStoryTitle), findsOneWidget);
  });

  testWidgets('EN switch + theme cycle: no exceptions, shell stays alive', (
    tester,
  ) async {
    await tester.pumpWidget(const PrintApp());
    await tester.pump(const Duration(milliseconds: 500));

    // Demo controls live in the AdawyAppBar: lang toggle ('EN' visible in
    // AR mode) + the brightness_auto theme icon (system -> light -> dark).
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    final en = AppStrings('en');
    expect(find.text(en.printHomeHeroTitle), findsOneWidget);

    // Theme cycle (pack phase-6 pattern): AnimatedTheme is a 200ms
    // transition  DOUBLE pump after each tap or the brightness (and the
    // icon that mirrors it) hasn't flipped yet.
    await tester.tap(find.byIcon(Icons.brightness_auto_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.light_mode_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));

    // Still alive in dark + EN: the shell navigation bar is intact
    // (labels only render on the ACTIVE capsule  assert the bar itself).
    expect(find.byType(AdawyBottomNav), findsOneWidget);
  });
}
