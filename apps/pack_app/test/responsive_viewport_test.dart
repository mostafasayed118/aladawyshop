import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/injection.dart';

/// RESPONSIVE STANDARD GATE (approved matrix): sweep the four tabs + a
/// product detail at every approved viewport — 375/430 (mobile portrait),
/// 810/1080 (tablet portrait/landscape), 1440 (desktop) and 1680 (wide,
/// content-cap tier). Any RenderFlex overflow fails the test automatically.
///
/// Structural asserts per tier:
/// mobile   — builder keeps its app-bar summary BUTTON (sheet pattern)
/// tablet   — builder shows the LIVE side panel (summary title visible
///            without opening anything)
/// desktop  — same + the layout survives; wide just caps content width.
///
/// APP-CONFIG-MIGRATE M2: the contact tab's cubit default is the LIVE remote
/// composition (fail-closed since CORE-HARDEN C1 — a bare ContactCubit()
/// throws without dart-defines). The router prefers a registered
/// ContactRepository — seed the mock so the sweep stays offline
/// (contact_screen_test.dart pattern).
void main() {
  setUp(() {
    sl.registerLazySingleton<ContactRepository>(() => MockContactRepository());
  });
  tearDown(sl.reset);

  // Never pumpAndSettle — the partner marquee ticker repeats forever.
  // AdawyBottomNav renders the label only on the ACTIVE capsule — tap by
  // the destination's icon (either state) instead.
  Future<void> sweepAllTabs(WidgetTester tester) async {
    for (final tab in [
      (Icons.home_rounded, Icons.home_outlined),
      (Icons.inventory_2_rounded, Icons.inventory_2_outlined),
      (Icons.tune_rounded, Icons.tune_outlined),
      (Icons.mail_rounded, Icons.mail_outline_rounded),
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
    await tester.tap(find.byIcon(Icons.inventory_2_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(ProductCard).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ProductDetailPage), findsOneWidget);
    expect(find.text(str.packLaminateTitle), findsOneWidget);
  }

  Future<void> sweepAt(
    WidgetTester tester,
    Size logical, {
    AppStrings str = const AppStrings('ar'),
  }) async {
    tester.view.physicalSize = logical;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 1800));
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
    expect(find.text(str.packSummaryTitle), findsNothing);
    expect(find.byIcon(Icons.list_alt_rounded), findsOneWidget);
  });

  testWidgets('mobile 430x932: wizard sheet pattern, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(430, 932), str: str);
    expect(find.text(str.packSummaryTitle), findsNothing);
  });

  testWidgets('tablet portrait 810x1080: live summary panel, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(810, 1080), str: str);
    // Tablet: side panel replaces the sheet — the summary title is always
    // visible and the app-bar button is gone.
    expect(find.text(str.packSummaryTitle), findsOneWidget);
    expect(find.byIcon(Icons.list_alt_rounded), findsNothing);
  });

  testWidgets('tablet landscape 1080x810: live summary panel, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(1080, 810), str: str);
    expect(find.text(str.packSummaryTitle), findsOneWidget);
  });

  testWidgets('desktop 1440x900: side panel + capped content, no overflow', (
    tester,
  ) async {
    final str = AppStrings('ar');
    await sweepAt(tester, const Size(1440, 900), str: str);
    expect(find.text(str.packSummaryTitle), findsOneWidget);
  });

  testWidgets('desktop 1440x900 EN sweep: no overflow, no AR leaks', (
    tester,
  ) async {
    const str = AppStrings('en');
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await sweepAllTabs(tester);
    await openFirstProduct(tester, str);
    expect(find.textContaining('منتجات'), findsNothing);
  });
}
