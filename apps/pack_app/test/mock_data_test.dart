import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/shared/data/mock_data.dart';
import 'package:pack_app/shared/domain/pack_models.dart';

void main() {
  group('site numbers', () {
    test('mirror the home strip', () {
      expect(siteNumbers.foundedYear, 1971);
      expect(siteNumbers.capacityTonsPerYear, 4500);
      expect(siteNumbers.printColors, 10);
      expect(siteNumbers.maxWebWidthMm, 1270);
    });
  });

  group('catalog (15 formats, 3 categories — aladawypack.com/products)', () {
    test('15 products with unique slugs', () {
      expect(products.length, 15);
      expect(products.map((p) => p.slug).toSet().length, 15);
    });

    test('category distribution: 1 roll, 7 bags, 7 specialty', () {
      expect(
        products.where((p) => p.category == ProductCategory.rolls).length,
        1,
      );
      expect(
        products.where((p) => p.category == ProductCategory.bags).length,
        7,
      );
      expect(
        products.where((p) => p.category == ProductCategory.specialty).length,
        7,
      );
    });

    test('every product carries AR/EN copy and a site image URL', () {
      for (final p in products) {
        expect(p.nameAr.isNotEmpty, true, reason: p.slug);
        expect(p.nameEn.isNotEmpty, true, reason: p.slug);
        expect(p.descAr.isNotEmpty, true, reason: p.slug);
        expect(p.descEn.isNotEmpty, true, reason: p.slug);
        expect(
          p.imageUrl,
          startsWith('https://aladawypack.com/wp-content/uploads/'),
          reason: p.slug,
        );
        expect(p.imageUrl, endsWith('.webp'), reason: p.slug);
      }
    });

    test('site slugs preserved for provenance', () {
      const expected = {
        'flexible-rolls',
        'plastic-and-paper-bags',
        'plastic-t-shirt-bag',
        'soft-handle-bag',
        'loop-handle-bag',
        'stand-up-pouch',
        'stand-up-pouch-with-zipper',
        'box-bag-with-pocket-zipper',
        'three-side-bag-with-zipper',
        'die-cut-bag',
        'center-seal-bag',
        'slider-zipper-lock-bag',
        'courier-bag',
        'spout-pouch',
        'ice-cream-cone',
      };
      expect(products.map((p) => p.slug).toSet(), expected);
    });
  });

  group('content parity', () {
    test('laminate explainer has the 7 layers', () {
      expect(laminateLayers.length, 7);
      expect(laminateLayers.map((l) => l.code).toList(), [
        'BOPP',
        'PET',
        'ALU',
        'BOPA',
        'LDPE',
        'LLDPE',
        'HDPE',
      ]);
    });

    test('partner marquee: 48 brands, most with logos', () {
      expect(partners.length, 48);
      expect(partners.map((p) => p.name).toSet().length, partners.length);
      expect(
        partners.where((p) => p.logoUrl != null).length,
        greaterThanOrEqualTo(20),
      );
      expect(partners.where((p) => p.name == 'Dettol').length, 1);
    });

    test('leadership 3 + management 8, all bilingual', () {
      expect(leadership.length, 3);
      expect(management.length, 8);
      for (final p in [...leadership, ...management]) {
        expect(p.nameAr.isNotEmpty, true, reason: p.nameEn);
        expect(p.roleAr.isNotEmpty, true, reason: p.nameEn);
      }
    });

    test('four process steps, numbered 1..4', () {
      expect(processSteps.map((s) => s.step).toList(), [1, 2, 3, 4]);
    });
  });

  group('bag builder option sets (site /build/)', () {
    test('counts mirror the wizard', () {
      expect(buildOptions.layers.length, 6); // 1..4 + multi + advise me
      expect(buildOptions.shapes.length, 5);
      expect(buildOptions.quantities.length, 13); // 2,500 .. 200,000+
      expect(buildOptions.materialFamilies.length, 3);
      expect(buildOptions.finishes.length, 8);
      expect(buildOptions.sizes.length, 12);
      expect(buildOptions.extras.length, 6);
    });

    test('all options bilingual with unique ids per set', () {
      for (final set in [
        buildOptions.layers,
        buildOptions.shapes,
        buildOptions.materialFamilies,
        buildOptions.finishes,
        buildOptions.sizes,
        buildOptions.extras,
      ]) {
        expect(set.map((o) => o.id).toSet().length, set.length);
        for (final o in set) {
          expect(o.labelAr.isNotEmpty, true, reason: o.id);
          expect(o.labelEn.isNotEmpty, true, reason: o.id);
        }
      }
    });

    test('BuildSpec builds up via copyWith (wizard draft)', () {
      const spec = BuildSpec(product: 'قهوة');
      final s2 = spec.copyWith(
        layers: '3',
        shape: 'stand-up',
        quantity: '25000',
      );
      final s3 = s2.copyWith(
        extras: ['zipper', 'degassing-valve'],
        finish: 'matte',
      );
      expect(s3.product, 'قهوة');
      expect(s3.layers, '3');
      expect(s3.shape, 'stand-up');
      expect(s3.quantity, '25000');
      expect(s3.finish, 'matte');
      expect(s3.extras, ['zipper', 'degassing-valve']);
      expect(s2.extras, isEmpty);
    });
  });
}
