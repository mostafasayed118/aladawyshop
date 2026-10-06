import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:pack_app/shared/data/mock_data.dart';

/// R3 test session: two a11y contracts from the pack R3 pass —
/// 1. the catalog->detail Hero tag (`pack-product-<slug>`) exists at BOTH
///    flight ends (card photo start, detail photo end);
/// 2. the bag-builder step dots carry Semantics(button) labels — completed
///    dots are announced as buttons, current/upcoming dots are NOT (forward
///    navigation stays gated).
void main() {
  // Tall standard-width viewport (390x2100 logical): the lazy grid builds
  // fully and taps land where expected (catalog_test pattern).
  void useTallView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 6300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  group('hero flight (catalog -> detail)', () {
    testWidgets('card tag == detail tag == pack-product-<slug>', (t) async {
      useTallView(t);
      await t.pumpWidget(const PackApp());
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byIcon(Icons.inventory_2_outlined).last);
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 100));

      // FLIGHT START: the first product card's hero.
      final card = find.ancestor(
        of: find.text(products.first.nameAr),
        matching: find.byType(ProductCard),
      );
      final startTag =
          t
                  .widget<Hero>(
                    find.descendant(of: card, matching: find.byType(Hero)),
                  )
                  .tag
              as String;
      expect(startTag, 'pack-product-${products.first.slug}');

      await t.tap(
        find
            .descendant(of: card, matching: find.text(products.first.nameAr))
            .first,
      );
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(ProductDetailPage), findsOneWidget);

      // FLIGHT END: the detail page's image hero carries the SAME tag.
      final endTag =
          t
                  .widget<Hero>(
                    find.descendant(
                      of: find.byType(ProductDetailPage),
                      matching: find.byType(Hero),
                    ),
                  )
                  .tag
              as String;
      expect(endTag, 'pack-product-${products.first.slug}');
      expect(endTag, startTag);
    });
  });

  group('bag-builder step dots semantics', () {
    final str = AppStrings('ar');

    Future<void> pumpBuilder(WidgetTester t) async {
      useTallView(t);
      await t.pumpWidget(const PackApp());
      await t.pump(const Duration(milliseconds: 100));
      // Tap the icon, not the label: the builder nav label text also
      // appears as a hero badge on the home page (bag_builder_test lesson).
      await t.tap(find.byIcon(Icons.tune_outlined));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 100));
    }

    testWidgets('completed dot is a labeled button; upcoming dots are not', (
      t,
    ) async {
      await pumpBuilder(t);

      // Step 0: EVERY dot is inert (i < current is false for all)…
      var node0 = t.getSemantics(find.byKey(const ValueKey('builder-dot-0')));
      expect(node0.flagsCollection.isButton, isFalse);
      expect(node0.label, str.packStepLayers);

      // …complete step 0 → dot 0 flips to a BUTTON announced by its step
      // title; the current + upcoming dots stay non-buttons.
      await t.tap(find.text('طبقتان').first);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.widgetWithText(FilledButton, str.packNext));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 300));

      node0 = t.getSemantics(find.byKey(const ValueKey('builder-dot-0')));
      expect(node0.flagsCollection.isButton, isTrue);
      expect(node0.label, str.packStepLayers);

      final node1 = t.getSemantics(find.byKey(const ValueKey('builder-dot-1')));
      expect(node1.flagsCollection.isButton, isFalse);
      expect(node1.label, str.packStepShape);

      final node2 = t.getSemantics(find.byKey(const ValueKey('builder-dot-2')));
      expect(node2.flagsCollection.isButton, isFalse);
    });
  });
}
