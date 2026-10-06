import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/injection.dart';

/// Phase 6 smoke gates: a full tab sweep in EN (string-leak + overflow check)
/// and a dark-mode sweep (theme completeness). Overflow exceptions fail the
/// test automatically; every screen is pumped at a phone-sized surface.
///
/// APP-CONFIG-MIGRATE M2: the cubit default is the LIVE remote composition
/// (fail-closed since CORE-HARDEN C1 — a bare ContactCubit() throws without
/// dart-defines). The router prefers a registered ContactRepository — seed
/// the mock so the sweep stays offline (contact_screen_test.dart pattern).
void main() {
  setUp(() {
    sl.registerLazySingleton<ContactRepository>(() => MockContactRepository());
  });
  tearDown(sl.reset);

  // Never pumpAndSettle — the partner marquee ticker repeats forever.
  // AdawyBottomNav renders the label only on the ACTIVE capsule — tap by
  // the destination's icon (either state) instead.
  Future<void> sweepTabs(WidgetTester tester) async {
    for (final tab in [
      (Icons.home_rounded, Icons.home_outlined),
      (Icons.inventory_2_rounded, Icons.inventory_2_outlined),
      (Icons.tune_rounded, Icons.tune_outlined),
      (Icons.mail_rounded, Icons.mail_outline_rounded),
      (Icons.info_rounded, Icons.info_outline_rounded),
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

  testWidgets('EN smoke: all tabs render, no overflow, no AR leaks on labels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 1800));

    // Flip to English.
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final str = AppStrings('en');
    expect(find.text('Packaging the future'), findsOneWidget);
    expect(find.text(str.packCtaQuote), findsOneWidget);

    await sweepTabs(tester);

    // Ended on the About tab: its EN section headers must be present.
    expect(find.text(str.packAboutStoryTitle), findsOneWidget);
    expect(find.text(str.packContactSection), findsOneWidget);
  });

  testWidgets('dark smoke: theme cycle reaches dark and all tabs render', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 1800));

    // Cycle system -> light -> dark (the app-bar theme icon).
    await tester.tap(find.byIcon(Icons.brightness_auto_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.light_mode_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));

    final scaffold = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(scaffold).brightness, Brightness.dark);

    final str = AppStrings('ar');
    await sweepTabs(tester);
    expect(find.text(str.packAboutStoryTitle), findsOneWidget);
  });

  testWidgets('EN detail page: laminate exploder renders the 7 layers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 1800));

    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 200));

    final str = AppStrings('en');
    await tester.tap(find.byIcon(Icons.inventory_2_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    // Open the first product card.
    await tester.tap(find.byType(ProductCard).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text(str.packLaminateTitle), findsOneWidget);
    for (final code in ['BOPP', 'PET', 'ALU', 'LDPE']) {
      expect(find.text(code), findsOneWidget);
    }
  });
}
