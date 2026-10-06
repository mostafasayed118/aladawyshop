import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';
import 'package:print_app/features/builder/data/print_quote_repository.dart';
import 'package:print_app/features/builder/presentation/steps/print_builder_steps.dart';
import 'package:print_app/injection.dart';
import 'package:print_app/shared/domain/print_models.dart';

/// R2 wiring gate for the print builder's submit-failure surface: a
/// failing repo leaves the localized error + the R2 retry button on the
/// contact step (retry re-fires submit), while earlier steps keep the
/// text-only failure — next() is what clears it.
void main() {
  group('print R2 submit-failure surface', () {
    final str = AppStrings('ar');

    setUp(() async {
      await sl.reset();
    });

    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1170, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }

    Future<void> pumpBuilder(WidgetTester tester) async {
      useTallView(tester);
      // The router hands the builder cubit whatever the sl carries — a
      // failing repo turns the mock submit into the R2 failure surface.
      sl.registerSingleton<PrintQuoteRepository>(_ScriptedPrintRepo());
      await tester.pumpWidget(const PrintApp());
      await tester.pump(const Duration(milliseconds: 500));
      // Tap the icon, not the label: the builder nav label text also
      // appears as the app-bar title once the tab opens.
      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> pickAndNext(WidgetTester tester, String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(FilledButton, str.printNext));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> walkOptionSteps(WidgetTester tester) async {
      await pickAndNext(tester, 'كوشيه 300جم');
      await pickAndNext(tester, 'A5');
      await pickAndNext(tester, 'تغليف مات');
      await pickAndNext(tester, '٥٠٠ نسخة');
    }

    Future<void> fillContact(WidgetTester tester) async {
      // Scope to the step widget: PageView cache keeps other pages' fields
      // in the tree, so a bare byType would hit the wrong page.
      final contactFields = find.descendant(
        of: find.byType(PrintContactStep),
        matching: find.byType(TextFormField),
      );
      // Pump after every enterText: the nav button's onPressed closure is
      // built from the stale state until a frame flushes the rebuild.
      await tester.enterText(contactFields.at(0), 'أحمد');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(contactFields.at(1), 'سيد');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(contactFields.at(3), 'ahmed@test.com');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(contactFields.at(4), '123456');
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> submitUntilFailure(WidgetTester tester) async {
      await walkOptionSteps(tester);
      await fillContact(tester);
      await tester.tap(find.widgetWithText(FilledButton, str.printSubmitCta));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.printSubmitError), findsOneWidget);
    }

    testWidgets(
      'submit failure renders the retry button; retry re-fires submit',
      (tester) async {
        await pumpBuilder(tester);
        await submitUntilFailure(tester);

        // R2: the contact step's failure surface carries the explicit retry.
        expect(
          find.widgetWithText(TextButton, str.commonRetry),
          findsOneWidget,
        );

        await tester.tap(find.widgetWithText(TextButton, str.commonRetry));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        // The scripted repo succeeds on call 2 — the retry landed the quote.
        expect(find.text(str.printSuccessTitle), findsOneWidget);
        expect(find.textContaining('PT-'), findsOneWidget);
        expect((sl<PrintQuoteRepository>() as _ScriptedPrintRepo).calls, 2);
      },
    );

    testWidgets('failure text persists on earlier steps; next() clears it', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await submitUntilFailure(tester);

      // Back to the quantity step: the failure TEXT stays (no state reset
      // on back), but the retry affordance is contact-step-only.
      await tester.tap(find.widgetWithText(OutlinedButton, str.printBack));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('04'), findsOneWidget);
      expect(find.text(str.printSubmitError), findsOneWidget);
      expect(find.widgetWithText(TextButton, str.commonRetry), findsNothing);

      // next() is the clearer: back on the contact step the failure is gone.
      await tester.tap(find.widgetWithText(FilledButton, str.printNext));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('05'), findsOneWidget);
      expect(find.text(str.printSubmitError), findsNothing);
    });
  });
}

/// Fails the FIRST submit, then succeeds — proves the retry re-fires the
/// honest submit path (call counter rides along).
class _ScriptedPrintRepo implements PrintQuoteRepository {
  int calls = 0;

  @override
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec) async {
    calls++;
    if (calls == 1) return const PrintQuoteFailure('simulated outage');
    return const PrintQuoteSuccess('PT-TEST-1');
  }
}
