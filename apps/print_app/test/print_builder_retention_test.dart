import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';
import 'package:print_app/features/builder/presentation/pages/print_builder_screen.dart';
import 'package:print_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:print_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:print_app/shared/data/mock_data.dart';

/// TASK PRINT-R1 commit 3 — the wizard keeps entered specs when the user
/// leaves the builder mid-flow and comes back. The cubit is route-scoped
/// (BlocProvider create on the /builder branch — NOT a get_it singleton;
/// get_it only holds the app-lifetime repository), so retention relies on
/// the IndexedStack shell keeping the branch mounted. These tests pin the
/// behavior so a future refactor can't silently drop drafts.
void main() {
  group('print builder: wizard state retained on back-nav', () {
    final str = AppStrings('ar');

    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1170, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }

    Future<void> pumpApp(WidgetTester tester) async {
      useTallView(tester);
      await tester.pumpWidget(const PrintApp());
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> openBuilder(WidgetTester tester) async {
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

    testWidgets('tab away mid-flow and back: step + selection survive', (
      tester,
    ) async {
      await pumpApp(tester);
      await openBuilder(tester);
      await pickAndNext(tester, 'كوشيه 300جم');
      expect(find.text('02'), findsOneWidget);

      // Leave mid-flow: home tab, then come back to the builder.
      await tester.tap(find.byIcon(Icons.home_outlined));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('01'), findsNothing);
      await openBuilder(tester);

      expect(find.text('02'), findsOneWidget);
      expect(find.text(str.printStepSize), findsOneWidget);
      expect(find.text('A5'), findsOneWidget);
    });

    testWidgets(
      'pre-visited builder: product CTA returns to the intact draft',
      (tester) async {
        await pumpApp(tester);
        await openBuilder(tester);
        await pickAndNext(tester, 'كوشيه 300جم');
        expect(find.text('02'), findsOneWidget);

        // Catalog -> product detail -> "get a quote like this" CTA.
        await tester.tap(find.text(str.printNavCatalog));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byType(ProductCard).first);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text(str.printCtaQuote));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 100));

        // Draft intact: still on step 02 with A5 visible, and the CTA did
        // not reset the flow to 01 (applyProduct is first-open only).
        expect(find.text('02'), findsOneWidget);
        expect(find.text('A5'), findsOneWidget);
        expect(find.byType(PrintBuilderScreen), findsOneWidget);
        expect(
          find.text('${str.printBuilderFrom} ${printProducts.first.slug}'),
          findsNothing,
          reason: 'pre-visited draft is not re-seeded by the CTA param',
        );
      },
    );
  });
}
