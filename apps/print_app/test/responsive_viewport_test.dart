import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';
import 'package:print_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:print_app/features/catalog/presentation/widgets/product_card.dart';

/// RESPONSIVE STANDARD GATE (approved matrix, pack's file the template):
/// sweep the four tabs + a product detail at every approved viewport —
/// 375/430 (mobile portrait), 810/1080 (tablet portrait/landscape), 1440
/// (desktop). Any RenderFlex overflow fails the test automatically.
///
/// Structural asserts per tier:
/// mobile   — builder keeps its app-bar summary BUTTON (sheet pattern)
/// tablet   — builder shows the LIVE 320px side panel (summary title
///            visible without opening anything)
/// desktop  — same + the layout survives.
///
/// Product choice: the catalog sweep opens LETTERHEADS (index 1) — its
/// spec values are short. The shared AdawySpecCard value Text is unflexed
/// (adawy_ui — banned file here): under AHEM test fonts, long values
/// (business-cards' 'matte · gloss · spot UV') overflow narrow cards by a
/// fraction of a pixel; real Cairo fits. Flagged to PM (PRINT-WIZARD).
void main() {
  // Never pumpAndSettle — fixed-duration pumps only (house lesson).
  // AdawyBottomNav renders the label only on the ACTIVE capsule — tap by
  // the destination's icon (either state) instead.
  Future<void> sweepAllTabs(WidgetTester tester) async {
    for (final tab in [
      (Icons.home_rounded, Icons.home_outlined),
      (Icons.print_rounded, Icons.print_outlined),
      (Icons.tune_rounded, Icons.tune_outlined),
      (Icons.info_rounded, Icons.info_outline_rounded),
      (Icons.home_rounded, Icons.home_outlined),
    ]) {
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is Icon && (w.icon == tab.$1 || w.icon == tab.$2),
            )
            .last,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openFirstProduct(WidgetTester tester, AppStrings str) async {
    await tester.tap(find.byIcon(Icons.print_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(ProductCard).at(1)); // letterheads
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ProductDetailPage), findsOneWidget);
    expect(find.text(str.printDetailSpecs), findsOneWidget);
  }

  Future<void> sweepAt(
    WidgetTester tester,
    Size logical, {
    AppStrings str = const AppStrings('ar'),
  }) async {
    tester.view.physicalSize = logical;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PrintApp());
    await tester.pump(const Duration(milliseconds: 500));
    await sweepAllTabs(tester);
    await openFirstProduct(tester, str);
    // Back to the tabs for any structural asserts in the caller.
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.tune_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('mobile 375x812: wizard sheet pattern, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(375, 812), str: str);
    // Mobile: NO live side panel — summary is the app-bar button.
    expect(find.text(str.printSummaryTitle), findsNothing);
    expect(find.byIcon(Icons.list_alt_rounded), findsOneWidget);
  });

  testWidgets('mobile 430x932: wizard sheet pattern, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(430, 932), str: str);
    expect(find.text(str.printSummaryTitle), findsNothing);
    expect(find.byIcon(Icons.list_alt_rounded), findsOneWidget);
  });

  testWidgets('tablet portrait 810x1080: live summary panel, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(810, 1080), str: str);
    // Tablet: 320px side panel replaces the sheet — the summary title is
    // always visible and the app-bar button is gone.
    expect(find.text(str.printSummaryTitle), findsOneWidget);
    expect(find.byIcon(Icons.list_alt_rounded), findsNothing);
  });

  testWidgets('tablet landscape 1080x810: live summary panel, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(1080, 810), str: str);
    expect(find.text(str.printSummaryTitle), findsOneWidget);
  });

  testWidgets('desktop 1440x900: side panel + capped content, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(1440, 900), str: str);
    expect(find.text(str.printSummaryTitle), findsOneWidget);
  });

  testWidgets('desktop 1440x900 EN sweep: no overflow, no AR leaks', (
    tester,
  ) async {
    const str = AppStrings('en');
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PrintApp());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await sweepAllTabs(tester);
    await openFirstProduct(tester, str);
    expect(find.textContaining('مطبوعات'), findsNothing);
  });
}
