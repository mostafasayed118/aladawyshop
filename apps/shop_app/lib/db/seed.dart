import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'app_database.dart';

/// Demo seed — transcribed 1:1 from the FROZEN demo's `MockData` (read-only).
///
/// Discrepancy on record (T7): the demo holds **8** products, not 53 — "53"
/// lives only in UI strings / the real site's business facts. Nothing is
/// invented here: [demoSeedProductCount] is 8, and sourcing the remaining 45
/// (site scrape vs manual entry) is a separate, explicitly approved task.
/// All 8 cover the 6 categories, every row `company_id='supplies'`.
const demoSeedProductCount = 8;

const demoSeedCategories = [
  'مستلزمات المائدة',
  'أكياس وتغليف',
  'فويل وورق',
  'لواصق',
  'أدوات المطبخ',
  'العناية بالمنزل',
];

class _SeedProduct {
  final String code;
  final String nameAr;
  final String nameEn;
  final String category;
  final double retail;
  final double wholesale;
  final String unit;
  final bool bestSeller;
  const _SeedProduct(
    this.code,
    this.nameAr,
    this.nameEn,
    this.category,
    this.retail,
    this.wholesale,
    this.unit, [
    this.bestSeller = false,
  ]);
}

const _seedProducts = [
  _SeedProduct('59', 'كوب شاي ورق ٧ أونصة', 'Paper Tea Cup 7oz', 'مستلزمات المائدة', 35, 30, 'باكو', true),
  _SeedProduct('136', 'كيس زيبر مكسرات', 'Zipper Nut Bags', 'أكياس وتغليف', 260, 245, 'كيلو', true),
  _SeedProduct('363', 'رول فويل ١٠ متر', 'Foil Roll 10m', 'فويل وورق', 60, 60, 'رول', true),
  _SeedProduct('229', 'بكرة لاصق كريستال ١٥٠ متر', 'Crystal Tape 150m', 'لواصق', 48, 40, 'قطعة', true),
  _SeedProduct('198', 'أعواد شيش طاووك', 'Skewer Sticks', 'أدوات المطبخ', 15, 12, 'باكو'),
  _SeedProduct('445', 'جوانتي ماسك قطن', 'Cotton Grip Gloves', 'العناية بالمنزل', 45, 45, 'قطعة'),
  _SeedProduct('216', 'شاليموه سوستة', 'Flexible Straws', 'مستلزمات المائدة', 28, 25, 'باكو'),
  _SeedProduct('314', 'شنطة وردة يد خارجية', 'Rose Handle Bag', 'أكياس وتغليف', 165, 150, 'كيلو'),
];

/// Idempotent: no-op when the tenant already has products. Returns rows added.
Future<int> seedSupplies(AppDatabase db, CompanyConfig company) async {
  final existing = await (db.selectOnly(db.products)
        ..where(db.products.companyId.equals(company.companyId))
        ..addColumns([db.products.id.count()]))
      .map((r) => r.read(db.products.id.count()))
      .getSingleOrNull();
  if ((existing ?? 0) > 0) return 0;

  const uuid = Uuid();
  await db.batch((b) {
    for (final p in _seedProducts) {
      b.insert(
        db.products,
        ProductsCompanion.insert(
          id: uuid.v4(),
          companyId: company.companyId,
          code: p.code,
          nameAr: p.nameAr,
          nameEn: p.nameEn,
          category: p.category,
          retailPrice: p.retail,
          wholesalePrice: Value(p.wholesale),
          unit: p.unit,
          bestSeller: Value(p.bestSeller),
        ),
      );
    }
  });
  return _seedProducts.length;
}
