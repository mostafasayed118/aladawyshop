import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const prefixes = {'https://site.com/products/': 'assets/pack/products/'};

  group('AdawyProductImage.assetPathFor', () {
    test('mapped URL resolves to the bundled asset', () {
      expect(
        AdawyProductImage.assetPathFor(
          'https://site.com/products/x.webp',
          prefixes,
        ),
        'assets/pack/products/x.webp',
      );
    });

    test('unknown host returns null (network fallback)', () {
      expect(
        AdawyProductImage.assetPathFor('https://example.com/x.webp', prefixes),
        isNull,
      );
    });
  });

  group('AdawyProductImage widget', () {
    testWidgets('bad asset renders errorWidget, never throws', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdawyProductImage(
            imageUrl: 'assets/does-not-exist.webp',
            errorWidget: (_, _, _) => const Icon(Icons.broken_image),
          ),
        ),
      );
      await tester.pump(); // asset fails -> network leg mounts…
      await tester.pump(); // …network 400 fails -> errorWidget
      expect(find.byIcon(Icons.broken_image), findsOneWidget);
    });

    testWidgets('empty imageUrl renders the fallback immediately', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: AdawyProductImage(imageUrl: '')),
      );
      await tester.pump();
      expect(find.byIcon(Icons.image_not_supported), findsOneWidget);
    });

    testWidgets('unmapped URL renders a network image', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdawyProductImage(
            imageUrl: 'https://example.com/x.webp',
            errorWidget: (_, _, _) => const Icon(Icons.broken_image),
          ),
        ),
      );
      await tester.pump();
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<NetworkImage>());
    });

    test('providerFor picks AssetImage vs NetworkImage', () {
      expect(
        AdawyProductImage.providerFor(
          'https://site.com/products/x.webp',
          prefixes,
        ),
        isA<AssetImage>(),
      );
      expect(
        AdawyProductImage.providerFor('https://example.com/x.webp', prefixes),
        isA<NetworkImage>(),
      );
    });
  });
}
