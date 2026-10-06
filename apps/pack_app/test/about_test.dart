import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/shared/data/mock_data.dart';

void main() {
  // The page is long — run tests against a tall, standard-width viewport
  // (390x2100 logical) so all sections build, then reset the view.
  Future<void> pumpAbout(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 6300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.info_outline_rounded).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('story + vision render', (tester) async {
    final str = AppStrings('ar');
    await pumpAbout(tester);
    expect(find.text(str.packAboutStoryTitle), findsOneWidget);
    expect(find.text(str.packAboutVision), findsOneWidget);
  });

  testWidgets('four ISO certifications', (tester) async {
    final str = AppStrings('ar');
    await pumpAbout(tester);
    for (final (code, _) in str.packCerts) {
      expect(find.text(code), findsOneWidget, reason: code);
    }
  });

  testWidgets('nine USPs numbered', (tester) async {
    final str = AppStrings('ar');
    await pumpAbout(tester);
    expect(find.text(str.packUspSection), findsOneWidget);
    for (var i = 1; i <= 9; i++) {
      expect(
        find.descendant(
          of: find.byType(CircleAvatar),
          matching: find.text('$i'),
        ),
        findsOneWidget,
        reason: 'USP badge $i',
      );
    }
    // Spot-check first and last USP titles.
    expect(find.text(str.packUsps.first.$1), findsOneWidget);
    expect(find.text(str.packUsps.last.$1), findsOneWidget);
  });

  testWidgets('leadership (3) + management (8) with roles', (tester) async {
    final str = AppStrings('ar');
    await pumpAbout(tester);
    expect(find.text(str.packLeadershipSection), findsOneWidget);
    expect(find.text(str.packManagementSection), findsOneWidget);
    for (final p in leadership) {
      expect(find.text(p.nameAr), findsOneWidget, reason: p.nameEn);
    }
    for (final p in management) {
      expect(find.text(p.nameAr), findsOneWidget, reason: p.nameEn);
    }
  });

  testWidgets('plants, export markets and direct contact', (tester) async {
    final str = AppStrings('ar');
    await pumpAbout(tester);
    for (final (name, _) in str.packPlants) {
      expect(find.text(name), findsOneWidget);
    }
    for (final market in str.packExportMarkets) {
      expect(find.text(market), findsOneWidget);
    }
    expect(find.text(packContact.phone), findsOneWidget);
    expect(find.text(packContact.email), findsOneWidget);
    expect(find.text(str.packFooterTagline), findsOneWidget);
  });
}
