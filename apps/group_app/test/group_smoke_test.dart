import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/app.dart';
import 'package:group_app/injection.dart';
import 'test_supabase_config.dart';

/// G2/G4a smoke gates (pack phase-6 pattern): a full 3-tab sweep in EN
/// (string-leak + overflow check) and a dark-mode sweep (theme
/// completeness). Overflow exceptions fail the test automatically; every
/// screen is pumped at a phone-sized surface. TEST LESSONS applied
/// (AGENTS §2): tall phone viewport, never pumpAndSettle, double-pump
/// every animated transition, scope tab-label finders to the NavigationBar
/// (labels are duplicated as page headings), GroupApp needs initDI() since
/// the G2 pages pull cubits from GetIt.
///
/// G4a lesson: in a widget test (FakeAsync) the real flutter_secure_storage
/// channel never completes — ChatAuthCubit.bootstrap() would hang forever.
/// Mock the channel so reads resolve to null (= signed out, instantly).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    await initDI(supabaseOverride: testSupabase);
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
      expect(tester.takeException(), isNull, reason: 'overflow on tab "$nav"');
      if (nav == str.groupNavChat) {
        // G4a: the signed-out chat tab auto-opens the auth bottom sheet —
        // dismiss it (barrier tap) so the sweep can continue.
        await tester.tapAt(const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'overflow/exception dismissing the auth sheet',
        );
      }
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

    // Ended on Chat: the signed-out gate is on screen (G4a scope 3 —
    // the sheet auto-opened and was dismissed by the sweep).
    expect(find.text(str.groupAuthSignedOutTitle), findsOneWidget);
    expect(find.text(str.groupAuthLoginCta), findsOneWidget);
  });

  testWidgets('dark smoke: theme cycle reaches dark and all tabs render', (
    tester,
  ) async {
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
    expect(find.text(AppStrings('ar').groupAuthSignedOutTitle), findsOneWidget);
    expect(find.text(AppStrings('ar').groupAuthLoginCta), findsOneWidget);
  });
}
