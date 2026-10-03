import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:pack_app/shared/data/mock_data.dart';

/// Note: the partner marquee runs a repeating ticker — never pumpAndSettle
/// here; pump explicit durations only.
void main() {
  Widget buildApp() => PackApp();

  testWidgets('home renders hero, numbers, process, partners, products', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    // Count-up stats share one 1600ms clock — the first pump STARTS the
    // ticker (value stays 0), the second one advances it past all intervals.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 1800));

    final str = AppStrings('ar');
    expect(find.text(str.packHeroTitle), findsOneWidget);
    expect(find.text(str.packCtaQuote), findsOneWidget);

    // By the numbers: founding year + capacity from SiteNumbers.
    expect(find.text('1971'), findsOneWidget);
    expect(find.text('4,500 t/yr'), findsOneWidget);

    // Four process step cards (numbered 1..4).
    expect(find.text('1'), findsWidgets);
    expect(find.text(str.packProcessSection), findsOneWidget);

    // Partner marquee starts with the first brand (duplicated list is lazy —
    // only the visible copy is built).
    expect(find.text('Abo El Seed'), findsOneWidget);

    // Catalogue preview cards.
    expect(find.text(products.first.nameAr), findsOneWidget);
    expect(find.text(str.packViewCatalog), findsOneWidget);

    // Closing CTA + footer tagline.
    expect(find.text(str.packCtaSection), findsOneWidget);
    expect(find.text(str.packFooterTagline), findsOneWidget);
  });

  testWidgets('bottom nav switches to the catalog tab', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 100));

    final str = AppStrings('ar');
    await tester.tap(find.text(str.packNavCatalog));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    // Catalog is real now (phase 2): search field + product grid.
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(ProductCard, skipOffstage: false), findsWidgets);
  });

  testWidgets('locale toggle flips the hero title to English', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Packaging the future'), findsOneWidget);
  });

  testWidgets('hero shows the four bundled plant photos', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('heroPlantCollage')),
        matching: find.byType(AdawyProductImage),
      ),
      findsNWidgets(factoryPhotos.length),
    );
  });
}
