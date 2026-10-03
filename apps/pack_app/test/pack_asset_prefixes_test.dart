import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';

// The URL→asset table moved out of the deleted pack image widget verbatim —
// these pin the bundle contract (assets/pack/ mirrors the site 1:1).
void main() {
  test('product URL maps to the bundled asset', () {
    expect(
      AdawyProductImage.assetPathFor(
        'https://aladawypack.com/wp-content/uploads/2026/09/flexible-rolls.webp',
        PackAssetPrefixes.table,
      ),
      'assets/pack/products/flexible-rolls.webp',
    );
  });

  test('partner logo URL maps to the bundled asset', () {
    expect(
      AdawyProductImage.assetPathFor(
        'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/partners/blue-fish.webp',
        PackAssetPrefixes.table,
      ),
      'assets/pack/partners/blue-fish.webp',
    );
  });

  test('leadership URL maps to the bundled asset', () {
    expect(
      AdawyProductImage.assetPathFor(
        'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/founder.webp',
        PackAssetPrefixes.table,
      ),
      'assets/pack/leadership/founder.webp',
    );
  });

  test('factory photo URL maps to the bundled asset', () {
    expect(
      AdawyProductImage.assetPathFor(
        'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/factory/press-operator.webp',
        PackAssetPrefixes.table,
      ),
      'assets/pack/factory/press-operator.webp',
    );
  });

  test('unknown host returns null (network fallback)', () {
    expect(
      AdawyProductImage.assetPathFor(
        'https://example.com/x.webp',
        PackAssetPrefixes.table,
      ),
      isNull,
    );
  });
}
