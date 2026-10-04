import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_l10n/app_strings_print.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';
import 'package:print_app/features/builder/presentation/steps/print_builder_steps.dart';

/// TASK PRINT-R1 commit 2 — validation fires on FOCUS-LOSS, not only on
/// submit: typing an invalid value stays quiet, leaving the field raises
/// the localized error, fixing it clears it. Submit stays the hard gate
/// (Next/Submit remain disabled while a step is invalid).
///
/// House lessons: no pumpAndSettle, double-pump the page animation, pump
/// after every enterText (Next closure reads stale state), step-scoped
/// finders (PageView cache keeps sibling pages built), tall viewport.
void main() {
  group('print builder: validate on leave', () {
    final str = AppStrings('ar');

    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1170, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }

    Future<void> pumpBuilder(WidgetTester tester) async {
      useTallView(tester);
      await tester.pumpWidget(const PrintApp());
      await tester.pump(const Duration(milliseconds: 500));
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

    /// Steps 0-3: paper, size, finish, quantity → lands on contact (05).
    Future<void> walkToContact(WidgetTester tester) async {
      await pickAndNext(tester, 'كوشيه 300جم');
      await pickAndNext(tester, 'A5');
      await pickAndNext(tester, 'تغليف مات');
      await pickAndNext(tester, '٥٠٠ نسخة');
    }

    Future<void> enterContact(
      WidgetTester tester,
      int fieldIndex,
      String text,
    ) async {
      final fields = find.descendant(
        of: find.byType(PrintContactStep),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(fieldIndex), text);
      await tester.pump(const Duration(milliseconds: 100));
    }

    FilledButton nextButton(WidgetTester tester) => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, str.printSubmitCta),
    );

    testWidgets('typing an invalid email stays quiet while focused', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await walkToContact(tester);
      await enterContact(tester, 3, 'not-an-email');

      expect(find.text(str.printErrEmail), findsNothing);
      expect(nextButton(tester).onPressed, isNull);
    });

    testWidgets('leaving the invalid email raises its localized error', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await walkToContact(tester);
      await enterContact(tester, 3, 'not-an-email');
      // Leave the email field by focusing the first-name field.
      await enterContact(tester, 0, 'أحمد');

      expect(find.text(str.printErrEmail), findsOneWidget);
      // Hard gate intact: submit stays disabled while the step is invalid.
      expect(nextButton(tester).onPressed, isNull);
      // Header still on the contact step — nothing navigated away.
      expect(find.text('05'), findsOneWidget);
    });

    testWidgets('fixing the value after the error clears it', (tester) async {
      await pumpBuilder(tester);
      await walkToContact(tester);
      await enterContact(tester, 3, 'not-an-email');
      await enterContact(tester, 0, 'أحمد');
      expect(find.text(str.printErrEmail), findsOneWidget);

      await enterContact(tester, 3, 'ahmed@test.com');
      expect(find.text(str.printErrEmail), findsNothing);
    });

    testWidgets('phone: too-short value errors on leave with its copy', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await walkToContact(tester);
      await enterContact(tester, 4, '123');
      await enterContact(tester, 0, 'أحمد');

      expect(find.text(str.printErrPhone), findsOneWidget);
      expect(nextButton(tester).onPressed, isNull);
    });

    testWidgets('required names error on leave, not while typing', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await walkToContact(tester);
      // Focus + clear the last-name field, then leave it via email.
      await enterContact(tester, 1, '');
      expect(find.text(str.printErrRequired), findsNothing);
      await enterContact(tester, 3, 'ahmed@test.com');

      expect(find.text(str.printErrRequired), findsOneWidget);
      expect(nextButton(tester).onPressed, isNull);
    });

    testWidgets('custom size: leaving it empty raises the error, Next gates', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await pickAndNext(tester, 'كوشيه 300جم');
      await tester.tap(find.text('مقاس مخصوص'));
      await tester.pump(const Duration(milliseconds: 100));
      final field = find.widgetWithText(TextFormField, str.printCustomSizeLabel);

      // Type then clear — the field was visited and left empty.
      await tester.enterText(field, '30');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(field, '');
      await tester.pump(const Duration(milliseconds: 100));
      // Leave the field: unfocus (an option-card tap does NOT move focus —
      // InkWell has no focus-on-tap).
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(str.printErrRequired), findsOneWidget);
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.printNext),
      );
      expect(next.onPressed, isNull);

      // Fixing the value clears the error and opens the gate.
      await tester.enterText(field, '30×40 سم');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.printErrRequired), findsNothing);
      final opened = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.printNext),
      );
      expect(opened.onPressed, isNotNull);
    });
  });
}
