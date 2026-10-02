import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/shared/content/catalog_models.dart';
import 'package:group_app/shared/content/catalog_repository.dart';

/// G3 catalog gates: the two bundled JSONs parse into typed models, the
/// counts match the source apps exactly (pack 15 formats, shop 53 items,
/// 7 laminate layers), identifiers are unique, every referenced image
/// exists on disk, and the shop price/qty fields are sane. The source of
/// truth is the SOURCE APPS' data (COPY rule) — these pins make any
/// silent drift loud.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final repo = CatalogRepository();
  late CatalogContent catalog;

  setUpAll(() async {
    catalog = await repo.load();
  });

  test('real counts: pack 15, shop 53, laminate 7', () {
    expect(
      catalog.packProducts.length,
      15,
      reason: 'pack catalogue drift vs apps/pack_app mock_data.dart',
    );
    expect(
      catalog.shopItems.length,
      53,
      reason: 'shop shelf drift vs apps/shop_app seed.dart',
    );
    expect(catalog.laminateLayers.length, 7);
  });

  test('identifiers unique, company ids pinned', () {
    expect(catalog.packProducts.map((p) => p.slug).toSet().length, 15);
    expect(catalog.shopItems.map((s) => s.code).toSet().length, 53);
    expect(catalog.packProducts.map((p) => p.companyId).toSet(), ['pack']);
    expect(catalog.shopItems.map((s) => s.companyId).toSet(), ['supplies']);
  });

  test('pack categories are the pinned enum, names complete both locales', () {
    for (final p in catalog.packProducts) {
      expect(
        ['rolls', 'bags', 'specialty'],
        contains(p.category),
        reason: '${p.slug} category',
      );
      expect(p.name.ar.isNotEmpty, true, reason: '${p.slug} name.ar');
      expect(p.name.en.isNotEmpty, true, reason: '${p.slug} name.en');
      expect(p.desc.ar.isNotEmpty, true, reason: '${p.slug} desc.ar');
      expect(p.desc.en.isNotEmpty, true, reason: '${p.slug} desc.en');
    }
  });

  test('shop fields sane: prices, qty rules, source urls', () {
    for (final s in catalog.shopItems) {
      expect(s.retail, greaterThan(0), reason: '${s.code} retail');
      expect(s.wholesale, greaterThan(0), reason: '${s.code} wholesale');
      expect(
        s.wholesale,
        lessThanOrEqualTo(s.retail),
        reason: '${s.code} wholesale above retail',
      );
      expect(s.minQty, greaterThanOrEqualTo(1), reason: '${s.code} minQty');
      expect(
        s.qtyMultiple,
        greaterThanOrEqualTo(1),
        reason: '${s.code} qtyMultiple',
      );
      expect(
        s.sourceUrl.startsWith('https://aladawyshop.com/'),
        true,
        reason: '${s.code} sourceUrl',
      );
      expect(s.name.ar.isNotEmpty, true, reason: '${s.code} name.ar');
      expect(s.name.en.isNotEmpty, true, reason: '${s.code} name.en');
    }
    // Guarantees the our-work strip always fills both halves (4 pack
    // formats + 4 shop best sellers, see OurWorkSection).
    expect(catalog.packProducts.length, greaterThanOrEqualTo(4));
    expect(
      catalog.shopItems.where((s) => s.bestSeller).length,
      greaterThanOrEqualTo(4),
      reason: 'strip needs 4 shop best sellers',
    );
  });

  test('every referenced image exists on disk (offline-first)', () {
    for (final p in catalog.packProducts) {
      expect(File(p.image).existsSync(), true, reason: p.image);
    }
    for (final s in catalog.shopItems) {
      expect(File(s.image).existsSync(), true, reason: s.image);
    }
  });

  test('laminate layers: pinned codes, indexed 1..7', () {
    final codes = catalog.laminateLayers.map((l) => l.code).toList();
    expect(codes, ['BOPP', 'PET', 'ALU', 'BOPA', 'LDPE', 'LLDPE', 'HDPE']);
    expect(catalog.laminateLayers.map((l) => l.index).toList(), [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
    ]);
    for (final l in catalog.laminateLayers) {
      expect(l.role.ar.isNotEmpty, true, reason: '${l.code} role.ar');
      expect(l.role.en.isNotEmpty, true, reason: '${l.code} role.en');
    }
  });
}
