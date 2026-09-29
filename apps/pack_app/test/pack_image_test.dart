import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/shared/widgets/pack_image.dart';

void main() {
  group('PackImage.assetPathFor', () {
    test('product URL maps to the bundled asset', () {
      expect(
        PackImage.assetPathFor(
            'https://aladawypack.com/wp-content/uploads/2026/09/flexible-rolls.webp'),
        'assets/pack/products/flexible-rolls.webp',
      );
    });

    test('partner logo URL maps to the bundled asset', () {
      expect(
        PackImage.assetPathFor(
            'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/partners/blue-fish.webp'),
        'assets/pack/partners/blue-fish.webp',
      );
    });

    test('leadership URL maps to the bundled asset', () {
      expect(
        PackImage.assetPathFor(
            'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/founder.webp'),
        'assets/pack/leadership/founder.webp',
      );
    });

    test('unknown host returns null (network fallback)', () {
      expect(
        PackImage.assetPathFor('https://example.com/x.webp'),
        isNull,
      );
    });
  });

  group('PackImage widget', () {
    testWidgets('bundled URL renders the asset', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: PackImage(
          imageUrl:
              'https://aladawypack.com/wp-content/uploads/2026/09/flexible-rolls.webp',
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<AssetImage>());
      expect(
          (image.image as AssetImage).assetName,
          'assets/pack/products/flexible-rolls.webp');
    });

    testWidgets('unknown URL falls back to the network', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: PackImage(
          imageUrl: 'https://example.com/x.webp',
          errorWidget: (_, _, _) => const Icon(Icons.broken_image),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(CachedNetworkImage), findsOneWidget);
    });

    testWidgets('providerFor returns AssetImage for bundled URLs',
        (tester) async {
      final provider = PackImage.providerFor(
          'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/partners/blue-fish.webp');
      expect(provider, isA<AssetImage>());
      final networkProvider =
          PackImage.providerFor('https://example.com/x.webp');
      expect(networkProvider, isA<CachedNetworkImageProvider>());
    });
  });
}
