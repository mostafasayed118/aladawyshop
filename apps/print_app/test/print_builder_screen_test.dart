import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';
import 'package:print_app/features/builder/presentation/steps/print_builder_steps.dart';
import 'package:print_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:print_app/shared/data/mock_data.dart';

/// Rehomed from pack_app's bag_builder_test harnesses (the approved port
/// template), adapted to print's 5-step wizard. House lessons baked in:
/// no pumpAndSettle (double-pump the page animation 50+300), pump after
/// every enterText (the Next closure reads stale state until a frame
/// flushes), step-scoped TextForm finders (PageView cache keeps sibling
/// pages built), tall viewport for the lazy option grid.
void main() {
  group('print builder screen (widget)', () {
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
      // Tap the icon, not the label: the builder nav label text also
      // appears as the app-bar title once the tab opens.
      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
    }

    // GOTCHA: a ticker starts counting at its FIRST frame  the pump right
    // after a tap only starts the page animation (t=0). Every animated
    // transition needs a second pump to actually advance past its duration.
    Future<void> pickAndNext(WidgetTester tester, String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(FilledButton, str.printNext));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> nextOnly(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, str.printNext));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
    }

    /// Steps 0-3: paper, size, finish, quantity.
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
      await tester.enterText(
        contactFields.at(4),
        '01012345678',
      ); // SW-2 UNFREEZE 2026-10-16 owner-ratified (Egyptian phone rule)
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> submitAndAwait(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, str.printSubmitCta));
      await tester.pump(const Duration(milliseconds: 700)); // mock latency
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('initial: opens at 01/05 with Next disabled', (tester) async {
      await pumpBuilder(tester);
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.printStepPaper), findsOneWidget);
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.printNext),
      );
      expect(next.onPressed, isNull);
    });

    testWidgets('gate: selection enables Next and 02/05 follows', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await tester.tap(find.text('كوشيه 300جم'));
      await tester.pump(const Duration(milliseconds: 100));
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.printNext),
      );
      expect(next.onPressed, isNotNull);
      await nextOnly(tester);
      expect(find.text('02'), findsOneWidget);
      expect(find.text(str.printStepSize), findsOneWidget);
      expect(find.text('A5'), findsOneWidget);
    });

    testWidgets('back returns to the previous step', (tester) async {
      await pumpBuilder(tester);
      await tester.tap(find.text('كوشيه 300جم'));
      await tester.pump(const Duration(milliseconds: 100));
      await nextOnly(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, str.printBack));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.printStepPaper), findsOneWidget);
    });

    testWidgets('summary sheet: empty then reflects selections', (
      tester,
    ) async {
      await pumpBuilder(tester);

      await tester.tap(find.byIcon(Icons.list_alt_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.printSummaryTitle), findsOneWidget);
      expect(find.text(str.printSummaryEmpty), findsOneWidget);
      await tester.tapAt(const Offset(20, 40)); // barrier dismiss
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('كوشيه 300جم'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.list_alt_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('كوشيه 300جم'), findsWidgets); // card + sheet row
    });

    testWidgets('custom size: follow-up field gates the Next button', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await pickAndNext(tester, 'كوشيه 300جم');
      // Custom reveals the free-text follow-up  gate stays closed.
      await tester.tap(find.text('مقاس مخصوص'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.printCustomSizeLabel), findsOneWidget);
      final next = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.printNext),
      );
      expect(next.onPressed, isNull);
      await tester.enterText(
        // AHEM-safe: match the field by its InputDecoration label.
        find.widgetWithText(TextFormField, str.printCustomSizeLabel),
        '30×40 سم',
      );
      await tester.pump(const Duration(milliseconds: 100));
      final opened = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, str.printNext),
      );
      expect(opened.onPressed, isNotNull);
    });

    testWidgets('full walk: fill, submit, success view with PT- reference', (
      tester,
    ) async {
      await pumpBuilder(tester);
      await walkOptionSteps(tester);

      // Step 4: merged contact.
      expect(find.text(str.printStepContact), findsOneWidget);
      await fillContact(tester);

      expect(
        find.widgetWithText(FilledButton, str.printSubmitCta),
        findsOneWidget,
      );
      await submitAndAwait(tester);

      expect(find.text(str.printSuccessTitle), findsOneWidget);
      expect(find.textContaining('PT-'), findsOneWidget);
    });

    testWidgets('success: new quote returns to 01/05', (tester) async {
      await pumpBuilder(tester);
      await walkOptionSteps(tester);
      await fillContact(tester);
      await submitAndAwait(tester);

      await tester.tap(
        find.widgetWithText(FilledButton, str.printSuccessNewQuote),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('01'), findsOneWidget);
      expect(find.text(str.printStepPaper), findsOneWidget);
    });

    testWidgets('success: home CTA switches to the home tab', (tester) async {
      await pumpBuilder(tester);
      await walkOptionSteps(tester);
      await fillContact(tester);
      await submitAndAwait(tester);

      // The home label also sits on the nav bar  scope to the TextButton.
      await tester.tap(find.widgetWithText(TextButton, str.printSuccessHome));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(str.printHomeHeroTitle), findsOneWidget);
    });

    testWidgets('product detail CTA hands the slug to the builder', (
      tester,
    ) async {
      // First-time open: home -> catalog -> detail -> CTA. The BlocProvider
      // only runs create once per branch, so a pre-visited builder tab would
      // never re-apply the ?from param (draft preservation is intentional).
      // 430 (approved mobile width): the detail page's shared AdawySpecCard
      // value Text is unflexed (adawy_ui) and AHEM test fonts push it 0.3px
      // past 390  real Cairo fits; flagged to PM, banned file here.
      tester.view.physicalSize = const Size(1290, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const PrintApp());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byIcon(Icons.print_outlined).last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(ProductCard).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(str.printCtaQuote));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('${str.printBuilderFrom} ${printProducts.first.slug}'),
        findsOneWidget,
      );
    });
  });
}
