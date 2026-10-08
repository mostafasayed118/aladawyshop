import 'dart:convert';
import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:uuid/uuid.dart';

import 'app_database.dart';

/// REAL catalog — the 53 products of aladawyshop.com (JSON-LD 2026-09-29,
/// owner consent), now a reviewed artifact in `assets/seed/products.json`
/// (SEED-JSON): store code, both prices, unit, Arabic description, order
/// floor (min_qty + multiples), bundled webp path, provenance source_url
/// and the stable category_code. Shelf flags: 6 bestSellers, 7 جديد, 19
/// with a TRUE wholesale tier and 10 retail-only (`wholesale: null` —
/// website shape, pricingShape → retailOnly; never silently re-priced to
/// retail). Website-parity mappings ride as CODE maps next to
/// [productCategoryCodeByName] (app_database.dart): category_code →
/// website slug + Arabic unit → website key — loader-validated below.
/// `options` (colour/size/scent, price-independent) is carried in the JSON
/// since the same parity round; storage/wiring lands with schema v15.
/// Parity: test/shop_db_test.dart.
const demoSeedProductCount = 53;

const demoSeedCategories = <String>[
  'مستلزمات المائدة',
  'أكياس وتغليف',
  'فويل وورق',
  'لواصق',
  'أدوات المطبخ',
  'العناية بالمنزل',
];

/// One parsed row of `assets/seed/products.json`.
typedef _SeedRow = ({
  String code,
  String nameAr,
  String nameEn,
  String category,
  String categoryCode,
  double retail,

  /// NULL = retail-only shape (website: "wholesale price on request") —
  /// must flow to [pricingShape] as retailOnly, never re-priced to retail.
  double? wholesale,
  String unit,
  String description,
  int minQty,
  int qtyMultiple,
  bool bestSeller,
  bool isNew,
  String imagePath,
  String sourceUrl,

  /// Website product options (colour/size/scent — README §12.4,
  /// price-independent): [{key, ar, en}] straight from the handoff shape.
  /// NULL = the product carries none (absent/empty `options` in the JSON).
  /// Storage: encoded to the canonical JSON TEXT of products.options_json
  /// (schema v15).
  List<Map<String, String>>? options,
});

/// W3-DATA: options parse — strict per-entry field checks (every option
/// needs non-empty key/ar/en strings; duplicate keys are a data bug, fail
/// loud). Absent or empty list → NULL (no options).
List<Map<String, String>>? _parseOptions(String code, dynamic raw) {
  if (raw == null || (raw is List && raw.isEmpty)) return null;
  if (raw is! List) throw StateError('seed row $code: bad "options"');
  String field(dynamic entry, String name) {
    if (entry is! Map) {
      throw StateError('seed row $code: option is not an object');
    }
    final v = entry[name];
    if (v is! String || v.isEmpty) {
      throw StateError('seed row $code: bad option "$name"');
    }
    return v;
  }

  final parsed = [
    for (final entry in raw)
      {
        'key': field(entry, 'key'),
        'ar': field(entry, 'ar'),
        'en': field(entry, 'en'),
      },
  ];
  if (parsed.map((o) => o['key']).toSet().length != parsed.length) {
    throw StateError('seed row $code: duplicate option keys');
  }
  return parsed;
}

/// STRICT parse: a missing/empty field throws — never seed half-empty.
_SeedRow _parseRow(Map<String, dynamic> j) {
  T req<T>(String key) {
    final v = j[key];
    if (v is! T || (v is String && v.isEmpty)) {
      throw StateError('seed row ${j['code']}: bad/missing "$key"');
    }
    return v;
  }

  final code = req<String>('code');

  return (
    code: code,
    nameAr: req<String>('name_ar'),
    nameEn: req<String>('name_en'),
    category: req<String>('category'),
    categoryCode: req<String>('category_code'),
    retail: req<num>('retail').toDouble(),

    // W3-DATA: nullable on purpose — the website's retail-only products
    // carry NO wholesale tier (absent/null stays null; a present value must
    // still be a number, strict as ever).
    wholesale: j['wholesale'] == null
        ? null
        : req<num>('wholesale').toDouble(),
    unit: req<String>('unit'),
    description: req<String>('description'),
    minQty: req<num>('min_qty').toInt(),
    qtyMultiple: req<num>('qty_multiple').toInt(),
    bestSeller: req<bool>('best_seller'),
    isNew: req<bool>('is_new'),
    imagePath: req<String>('image_path'),
    sourceUrl: req<String>('source_url'),
    options: _parseOptions(code, j['options']),
  );
}

/// Reads the catalog: production/testWidgets via the asset bundle; plain
/// `test()` harnesses (no binding — rootBundle throws) read the file from
/// the package root. `cache: false`: a cache entry populated outside the
/// test zone (setUpAll) hangs testWidgets' post-body check — read fresh.
Future<String> _readSeedJson() async {
  const asset = 'assets/seed/products.json';
  try {
    return await rootBundle.loadString(asset, cache: false);
  } catch (_) {
    return File(asset).readAsString();
  }
}

/// Loads + validates the bundled catalog — FAILS LOUD on any drift from the
/// reviewed artifact: wrong count, unknown category, or a category_code that
/// no longer matches [productCategoryCodeByName] (TINT-CODE v12 truth).
Future<List<_SeedRow>> _loadSeedProducts() async {
  final doc = jsonDecode(await _readSeedJson()) as Map<String, dynamic>;
  final rows = doc['products'];
  if (rows is! List || rows.length != demoSeedProductCount) {
    throw StateError(
      'seed catalog: expected $demoSeedProductCount rows, '
      'got ${rows is List ? rows.length : 'non-list'}',
    );
  }
  final parsed = [
    for (final row in rows) _parseRow(row as Map<String, dynamic>),
  ];
  for (final p in parsed) {
    if (!demoSeedCategories.contains(p.category)) {
      throw StateError('seed row ${p.code}: unknown category "${p.category}"');
    }
    final expected = productCategoryCodeByName[p.category];
    if (expected != p.categoryCode) {
      throw StateError(
        'seed row ${p.code}: category_code "${p.categoryCode}" != '
        'productCategoryCodeByName["$expected"]',
      );
    }
    // W3-DATA: the website-parity maps must resolve for EVERY seeded row —
    // an unmapped category/unit is a parity drift, not a silent gap.
    if (!websiteCategorySlugByAppCode.containsKey(p.categoryCode)) {
      throw StateError(
        'seed row ${p.code}: no website slug for category_code '
        '"${p.categoryCode}"',
      );
    }
    if (!websiteUnitKeyByArabicUnit.containsKey(p.unit)) {
      throw StateError(
        'seed row ${p.code}: no website unit key for "${p.unit}"',
      );
    }
  }
  return parsed;
}

/// Idempotent: no-op when the tenant already has products. Returns rows added.
Future<int> seedSupplies(AppDatabase db, CompanyConfig company) async {
  final existing =
      await (db.selectOnly(db.products)
            ..where(db.products.companyId.equals(company.companyId))
            ..addColumns([db.products.id.count()]))
          .map((r) => r.read(db.products.id.count()))
          .getSingleOrNull();
  if ((existing ?? 0) > 0) return 0;

  final seedProducts = await _loadSeedProducts();
  const uuid = Uuid();
  await db.batch((b) {
    for (final p in seedProducts) {
      b.insert(
        db.products,
        ProductsCompanion.insert(
          id: uuid.v4(),
          companyId: company.companyId,
          code: p.code,
          nameAr: p.nameAr,
          nameEn: p.nameEn,
          category: p.category,
          // TINT-CODE (v12): the code comes from the row itself, validated
          // in the loader against the map the v12 upgrade arm backfills from.
          categoryCode: Value(p.categoryCode),
          retailPrice: p.retail,
          wholesalePrice: Value(p.wholesale),
          unit: p.unit,
          imagePath: Value(p.imagePath),
          bestSeller: Value(p.bestSeller),
          description: Value(p.description),
          minQty: Value(p.minQty),
          qtyMultiple: Value(p.qtyMultiple),
          isNew: Value(p.isNew),
          sourceUrl: Value(p.sourceUrl),
          // W3-DATA (v15): canonical JSON TEXT of [{key, ar, en}]; NULL
          // when the product carries no options (absent/empty in the seed).
          optionsJson: Value(
            p.options == null ? null : jsonEncode(p.options),
          ),
        ),
      );
    }
  });
  return seedProducts.length;
}
