import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';

/// TINT-CODE (schema v12): the tint ladder keys off the stable
/// `products.category_code` column. This pins PARITY with the retired
/// Arabic-name map — each of the 5 coded families must resolve to the SAME
/// role pair its Arabic key carried, while 'home_care' (never mapped) and
/// NULL/unknown ride the same default fallback as before. The Arabic name
/// is NO LONGER a key.
void main() {
  testWidgets('category codes resolve to the legacy Arabic-key tint pairs', (
    tester,
  ) async {
    late ColorScheme scheme;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            scheme = Theme.of(context).colorScheme;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    // Transcribed from the retired _tintByCategory map (pre-v12
    // product_card.dart) — the parity contract, not a style choice.
    expect(ProductCard.tintFor('tableware', scheme), [
      scheme.primary,
      scheme.tertiary,
    ]);
    expect(ProductCard.tintFor('bags_wrap', scheme), [
      scheme.secondary,
      scheme.primary,
    ]);
    expect(ProductCard.tintFor('foil_paper', scheme), [
      scheme.tertiary,
      scheme.secondary,
    ]);
    expect(ProductCard.tintFor('adhesives', scheme), [
      scheme.primary,
      scheme.secondary,
    ]);
    expect(ProductCard.tintFor('kitchen_tools', scheme), [
      scheme.secondary,
      scheme.tertiary,
    ]);

    // home_care was never in the old map → default pair, then and now.
    expect(ProductCard.tintFor('home_care', scheme), [
      scheme.tertiary,
      scheme.primary,
    ]);
    // NULL (pull-applied row / unknown future category) and a raw Arabic
    // name both ride the default — the name is not a key anymore.
    expect(ProductCard.tintFor(null, scheme), [
      scheme.tertiary,
      scheme.primary,
    ]);
    expect(ProductCard.tintFor('مستلزمات المائدة', scheme), [
      scheme.tertiary,
      scheme.primary,
    ]);
  });
}
