import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'app_database.dart';

/// Demo seed — 8 rows transcribed 1:1 from the FROZEN demo's `MockData`
/// (read-only) + 40 SYNTHETIC rows invented for UI/scale testing.
///
/// Honesty on record: the synthetic rows are NOT real store products and were
/// NOT taken from aladawyshop.com. The real site lists 53 items, the frozen
/// demo holds 8, this seed holds 48 (8 per category) so grids, search and
/// pricing resolve against a fuller shelf. Same columns, same code style,
/// same retail/wholesale pattern as the original 8 — no images, no extra
/// descriptions. [demoSeedProductCount] is 48.
const demoSeedProductCount = 48;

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

/// The 40 synthetic rows: same shape, same code style (short numerics, unique
/// per tenant), same 0–20% wholesale gap, `bestSeller` on a few only.
/// Codes live in 6xx–9xx so they sort AFTER the original 8 (`repo.all()`
/// orders by code as text) — existing viewport tests keep seeing the original
/// shelf first. Every row `company_id='supplies'`, sync-link columns null.
const _syntheticProducts = [
  // ── مستلزمات المائدة (has 59, 216) ──
  _SeedProduct('601', 'طبق ورق مسطح 26سم', 'Flat Paper Plate 26cm', 'مستلزمات المائدة', 42, 36, 'باكو'),
  _SeedProduct('602', 'شوكة بلاستيك سودا تقيلة', 'Heavy Black Plastic Fork', 'مستلزمات المائدة', 55, 48, 'باكو', true),
  _SeedProduct('603', 'سكينة بلاستيك شفاف', 'Clear Plastic Knife', 'مستلزمات المائدة', 50, 50, 'باكو'),
  _SeedProduct('604', 'منديل سفرة مجوز', '2-Ply Dinner Napkin', 'مستلزمات المائدة', 38, 32, 'باكو'),
  _SeedProduct('605', 'كوب قهوة ورق 4 أونصة', 'Paper Coffee Cup 4oz', 'مستلزمات المائدة', 30, 26, 'باكو'),
  _SeedProduct('606', 'علبة برجر كرافت', 'Kraft Burger Box', 'مستلزمات المائدة', 65, 58, 'باكو'),
  // ── أدوات المطبخ (has 198) ──
  _SeedProduct('611', 'إسفنجة مواعين خشنة', 'Scouring Kitchen Sponge', 'أدوات المطبخ', 18, 15, 'باكو'),
  _SeedProduct('612', 'سلك مواعين ستانلس', 'Stainless Scouring Pad', 'أدوات المطبخ', 22, 19, 'باكو'),
  _SeedProduct('613', 'جوانتي مطبخ لاتكس', 'Latex Kitchen Gloves', 'أدوات المطبخ', 40, 35, 'باكو', true),
  _SeedProduct('614', 'فوطة مطبخ قطن', 'Cotton Kitchen Towel', 'أدوات المطبخ', 30, 27, 'قطعة'),
  _SeedProduct('615', 'مصفاة بلاستيك', 'Plastic Strainer', 'أدوات المطبخ', 55, 50, 'قطعة'),
  _SeedProduct('616', 'قطاعة خضار يدوي', 'Manual Vegetable Cutter', 'أدوات المطبخ', 85, 78, 'قطعة'),
  _SeedProduct('617', 'مشبك أكياس', 'Food Bag Clip Set', 'أدوات المطبخ', 25, 22, 'باكو'),
  // ── أكياس وتغليف (has 136, 314) ──
  _SeedProduct('701', 'كيس ساندوتش ورق', 'Paper Sandwich Bag', 'أكياس وتغليف', 25, 22, 'كيلو'),
  _SeedProduct('702', 'رول ستريتش شفاف 50سم', 'Clear Stretch Film Roll 50cm', 'أكياس وتغليف', 180, 165, 'رول', true),
  _SeedProduct('703', 'شنطة قماش غير منسوج', 'Non-Woven Fabric Bag', 'أكياس وتغليف', 22, 18, 'قطعة'),
  _SeedProduct('704', 'كيس حفظ شفاف بسوستة', 'Clear Zip Storage Bag', 'أكياس وتغليف', 70, 63, 'باكو'),
  _SeedProduct('705', 'شنطة هدايا كرافت بيد', 'Kraft Gift Bag with Handles', 'أكياس وتغليف', 35, 30, 'قطعة'),
  _SeedProduct('706', 'بابلز تغليف فقاعات', 'Bubble Wrap Roll', 'أكياس وتغليف', 120, 108, 'رول'),
  // ── فويل وورق (has 363) ──
  _SeedProduct('801', 'ورق زبدة 30سم', 'Parchment Baking Paper 30cm', 'فويل وورق', 48, 44, 'رول'),
  _SeedProduct('802', 'رول نايلون غذائي 45سم', 'Cling Food Wrap 45cm', 'فويل وورق', 52, 47, 'رول'),
  _SeedProduct('803', 'ورق كرافت لف 70سم', 'Kraft Wrapping Paper 70cm', 'فويل وورق', 40, 36, 'رول'),
  _SeedProduct('804', 'صينية فويل مستطيلة', 'Rectangular Foil Tray', 'فويل وورق', 33, 29, 'باكو', true),
  _SeedProduct('805', 'غطا صينية فويل', 'Foil Tray Lid', 'فويل وورق', 28, 25, 'باكو'),
  _SeedProduct('806', 'ورق ألومنيوم تقيل', 'Heavy Aluminum Foil Roll', 'فويل وورق', 210, 195, 'رول'),
  _SeedProduct('807', 'مفرش سفرة بلاستيك رول', 'Plastic Table Cover Roll', 'فويل وورق', 75, 68, 'رول'),
  // ── لواصق (has 229) ──
  _SeedProduct('901', 'بكرة سلوتيب عريض 48مم', 'Wide Packing Tape 48mm', 'لواصق', 32, 27, 'قطعة', true),
  _SeedProduct('902', 'سلوتيب شفاف رفيع 24مم', 'Clear Tape Narrow 24mm', 'لواصق', 18, 16, 'قطعة'),
  _SeedProduct('903', 'دبل فيس فوم', 'Double-Sided Foam Tape', 'لواصق', 45, 40, 'قطعة'),
  _SeedProduct('904', 'لاصق ماسك دهانات', 'Painter Masking Tape', 'لواصق', 27, 24, 'قطعة'),
  _SeedProduct('905', 'أمير لاصق سريع', 'Super Glue Tube', 'لواصق', 15, 13, 'قطعة'),
  _SeedProduct('906', 'شمع مسدس رفيع', 'Glue Gun Stick Slim', 'لواصق', 12, 10, 'قطعة'),
  _SeedProduct('907', 'ستيكر سعر أبيض', 'White Price Sticker Roll', 'لواصق', 20, 18, 'رول'),
  // ── العناية بالمنزل (has 445) ──
  _SeedProduct('951', 'ملمع زجاج بخاخ', 'Glass Cleaner Spray', 'العناية بالمنزل', 48, 43, 'قطعة'),
  _SeedProduct('952', 'منظف أرضيات لافندر', 'Lavender Floor Cleaner', 'العناية بالمنزل', 65, 58, 'قطعة', true),
  _SeedProduct('953', 'صابون مواعين ليمون', 'Lemon Dish Soap', 'العناية بالمنزل', 38, 34, 'قطعة'),
  _SeedProduct('954', 'فرشة تواليت', 'Toilet Brush', 'العناية بالمنزل', 45, 40, 'قطعة'),
  _SeedProduct('955', 'جاروف ومقشة', 'Dustpan and Broom Set', 'العناية بالمنزل', 95, 88, 'قطعة'),
  _SeedProduct('956', 'أكياس قمامة كبيرة', 'Large Garbage Bags', 'العناية بالمنزل', 58, 52, 'باكو'),
  _SeedProduct('957', 'فوطة مايكروفايبر', 'Microfiber Cloth', 'العناية بالمنزل', 32, 28, 'باكو'),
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
    for (final p in [..._seedProducts, ..._syntheticProducts]) {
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
  return _seedProducts.length + _syntheticProducts.length;
}
