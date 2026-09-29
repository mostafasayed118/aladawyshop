import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'app_database.dart';

/// REAL catalog — the 53 products of aladawyshop.com, transcribed from the
/// site's own structured JSON-LD data (2026-09-29), with the owner's consent.
/// Every row carries the store code, both official prices (retail/wholesale),
/// the unit, the Arabic description, the order floor (min_qty + multiples)
/// and the bundled webp under `assets/products/{code}.webp` (source_url keeps
/// the provenance link). On the real shelf: 6 bestSellers, 7 جديد, 19 rows
/// with a TRUE wholesale tier (1.2–25% below retail — no fixed gap) — the
/// remaining 34 price both tiers identically. `nameEn` holds the site's own
/// English names (already extracted; the UI stays Arabic-first for now).
///
/// Parity numbers are asserted in test/shop_db_test.dart.
const demoSeedProductCount = 53;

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
  final String description;
  final int minQty;
  final int qtyMultiple;
  final bool bestSeller;
  final bool isNew;
  final String imagePath;
  final String sourceUrl;
  const _SeedProduct({
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.category,
    required this.retail,
    required this.wholesale,
    required this.unit,
    required this.description,
    required this.minQty,
    required this.qtyMultiple,
    this.bestSeller = false,
    this.isNew = false,
    required this.imagePath,
    required this.sourceUrl,
  });
}

const _seedProducts = [
    _SeedProduct(code: '59', nameAr: 'كوب شاي ورق ٧ أونصة', nameEn: 'Paper Tea Cup, 7 oz', category: 'مستلزمات المائدة', retail: 30, wholesale: 28, unit: 'باكو', description: 'كوب ورق بجدار واحد لتقديم الشاي. متوفر بعمق.', minQty: 20, qtyMultiple: 10, bestSeller: true, isNew: false, imagePath: 'assets/products/59.webp', sourceUrl: 'https://aladawyshop.com/product/paper-tea-cup-7oz/'),
    _SeedProduct(code: '136', nameAr: 'كيس زيبر مكسرات', nameEn: 'Zipper Nut Bags', category: 'أكياس وتغليف', retail: 245, wholesale: 242, unit: 'كيلو', description: 'أكياس زيبر قابلة لإعادة الغلق للمكسرات والمواد الجافة، تُباع بالكيلو.', minQty: 3, qtyMultiple: 1, bestSeller: true, isNew: false, imagePath: 'assets/products/136.webp', sourceUrl: 'https://aladawyshop.com/product/zipper-nut-bags/'),
    _SeedProduct(code: '363', nameAr: 'رول فويل ١٠ متر', nameEn: 'Aluminium Foil Roll, 10 m', category: 'فويل وورق', retail: 60, wholesale: 60, unit: 'رول', description: 'فويل مطبخ عشرة أمتار. متوفر بكميات طول السنة.', minQty: 12, qtyMultiple: 6, bestSeller: true, isNew: false, imagePath: 'assets/products/363.webp', sourceUrl: 'https://aladawyshop.com/product/foil-roll-10m/'),
    _SeedProduct(code: '229', nameAr: 'بكرة لاصق كريستال ١٥٠ متر', nameEn: 'Crystal Tape, 150 m', category: 'لواصق', retail: 40, wholesale: 38, unit: 'قطعة', description: 'لاصق تغليف شفاف، بكرة ١٥٠ مترًا. صنف سريع دائم.', minQty: 24, qtyMultiple: 12, bestSeller: true, isNew: false, imagePath: 'assets/products/229.webp', sourceUrl: 'https://aladawyshop.com/product/crystal-tape-150m/'),
    _SeedProduct(code: '198', nameAr: 'أعواد شيش طاووك', nameEn: 'Shish Tawook Skewers', category: 'أدوات المطبخ', retail: 12, wholesale: 10, unit: 'باكو', description: 'أعواد بامبو بثلاثة أطوال. حركة كثيفة في موسم الشوي.', minQty: 10, qtyMultiple: 5, bestSeller: true, isNew: false, imagePath: 'assets/products/198.webp', sourceUrl: 'https://aladawyshop.com/product/skewer-sticks/'),
    _SeedProduct(code: '445', nameAr: 'جوانتي ماسك قطن', nameEn: 'Cotton Grip Gloves', category: 'العناية بالمنزل', retail: 45, wholesale: 45, unit: 'قطعة', description: 'جوانتي قطن بكف مانع للانزلاق، لحمل الصواني الساخنة.', minQty: 12, qtyMultiple: 6, bestSeller: true, isNew: false, imagePath: 'assets/products/445.webp', sourceUrl: 'https://aladawyshop.com/product/cotton-grip-gloves/'),
    _SeedProduct(code: '224', nameAr: 'كوب شاي ورق ٩ أونصة', nameEn: 'Paper Tea Cup, 9 oz', category: 'مستلزمات المائدة', retail: 32, wholesale: 30, unit: 'باكو', description: 'كوب الشاي الأكبر — نفس الجدار وسعة أكبر.', minQty: 20, qtyMultiple: 10, bestSeller: false, isNew: false, imagePath: 'assets/products/224.webp', sourceUrl: 'https://aladawyshop.com/product/paper-tea-cup-9oz/'),
    _SeedProduct(code: '107', nameAr: 'كوب قهوة ٤ أونصة', nameEn: 'Coffee Cup, 4 oz', category: 'مستلزمات المائدة', retail: 25, wholesale: 23, unit: 'باكو', description: 'مقاس الإسبريسو والقهوة التركي، جدار واحد.', minQty: 20, qtyMultiple: 10, bestSeller: false, isNew: false, imagePath: 'assets/products/107.webp', sourceUrl: 'https://aladawyshop.com/product/coffee-cup-4oz/'),
    _SeedProduct(code: '212', nameAr: 'كوب سعودي أبيض', nameEn: 'Saudi Cup, White', category: 'مستلزمات المائدة', retail: 22, wholesale: 20, unit: 'باكو', description: 'كوب سعودي بدون يد، أبيض، خمسون في الباكو.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/212.webp', sourceUrl: 'https://aladawyshop.com/product/saudi-cup-white/'),
    _SeedProduct(code: '308', nameAr: 'معلقة تركي أبيض', nameEn: 'Turkish Spoon, White', category: 'مستلزمات المائدة', retail: 20, wholesale: 17, unit: 'باكو', description: 'معلقة بلاستيك بيضاء قصيرة، خمسون في الباكو.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/308.webp', sourceUrl: 'https://aladawyshop.com/product/turkish-spoon-white/'),
    _SeedProduct(code: '71', nameAr: 'معالق ألوان', nameEn: 'Coloured Spoons', category: 'مستلزمات المائدة', retail: 15, wholesale: 12, unit: 'باكو', description: 'ألوان متنوعة، خمسة وعشرون في الباكو.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/71.webp', sourceUrl: 'https://aladawyshop.com/product/colored-spoons/'),
    _SeedProduct(code: '216', nameAr: 'شاليموه سوستة', nameEn: 'Flexible Straws', category: 'مستلزمات المائدة', retail: 25, wholesale: 20, unit: 'باكو', description: 'شاليموه قابل للثني بألوان متنوعة.', minQty: 20, qtyMultiple: 10, bestSeller: false, isNew: true, imagePath: 'assets/products/216.webp', sourceUrl: 'https://aladawyshop.com/product/flexible-straws/'),
    _SeedProduct(code: '329', nameAr: 'ورق كات كيك', nameEn: 'Cupcake Liners', category: 'مستلزمات المائدة', retail: 20, wholesale: 20, unit: 'باكو', description: 'ورق مقاوم للدهون للكب كيك وتقطيع التورت.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/329.webp', sourceUrl: 'https://aladawyshop.com/product/cupcake-liners/'),
    _SeedProduct(code: '386', nameAr: 'مفرش سفرة', nameEn: 'Table Cover Roll', category: 'مستلزمات المائدة', retail: 80, wholesale: 80, unit: 'رول', description: 'مفرش سفرة يُستخدم مرة واحدة، يُباع بالكيلو.', minQty: 5, qtyMultiple: 1, bestSeller: false, isNew: false, imagePath: 'assets/products/386.webp', sourceUrl: 'https://aladawyshop.com/product/table-cover-roll/'),
    _SeedProduct(code: '283', nameAr: 'رول سفرة ألوان', nameEn: 'Coloured Table Roll', category: 'مستلزمات المائدة', retail: 40, wholesale: 40, unit: 'رول', description: 'رول سفرة نصف كيلو بالألوان للمناسبات والتقديم.', minQty: 5, qtyMultiple: 1, bestSeller: false, isNew: false, imagePath: 'assets/products/283.webp', sourceUrl: 'https://aladawyshop.com/product/table-roll-colored/'),
    _SeedProduct(code: '4', nameAr: 'كيس أورينتد سادة', nameEn: 'Oriented Plain Bags', category: 'أكياس وتغليف', retail: 140, wholesale: 135, unit: 'كيلو', description: 'أكياس فيلم أورينتد شفافة بدون طباعة، بأربعة مقاسات.', minQty: 5, qtyMultiple: 1, bestSeller: false, isNew: false, imagePath: 'assets/products/4.webp', sourceUrl: 'https://aladawyshop.com/product/oriented-plain-bags/'),
    _SeedProduct(code: '354', nameAr: 'رول أكياس ثلاجة', nameEn: 'Fridge Bag Roll', category: 'أكياس وتغليف', retail: 40, wholesale: 35, unit: 'باكو', description: 'أكياس ثلاجة ٢٠ × ٣٥ سم على رول مخرّم.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/354.webp', sourceUrl: 'https://aladawyshop.com/product/fridge-bags-roll/'),
    _SeedProduct(code: '352', nameAr: 'رول قمامة', nameEn: 'Bin Liner Roll', category: 'أكياس وتغليف', retail: 70, wholesale: 70, unit: 'كيلو', description: 'أكياس قمامة على رول، تُباع بالكيلو.', minQty: 5, qtyMultiple: 1, bestSeller: false, isNew: false, imagePath: 'assets/products/352.webp', sourceUrl: 'https://aladawyshop.com/product/garbage-bag-roll/'),
    _SeedProduct(code: '74', nameAr: 'شنط أهلاً وسهلاً', nameEn: 'Ahlan Wa Sahlan Carriers', category: 'أكياس وتغليف', retail: 85, wholesale: 82, unit: 'كيلو', description: 'شنط مطبوعة بثلاثة مقاسات.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/74.webp', sourceUrl: 'https://aladawyshop.com/product/welcome-bags/'),
    _SeedProduct(code: '314', nameAr: 'شنطة وردة يد خارجية', nameEn: 'Rose Handle Carrier', category: 'أكياس وتغليف', retail: 150, wholesale: 147, unit: 'كيلو', description: 'شنطة مطبوعة بيد خارجية.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: true, imagePath: 'assets/products/314.webp', sourceUrl: 'https://aladawyshop.com/product/rose-handle-bag/'),
    _SeedProduct(code: '358', nameAr: 'ورق اير فراير مدور', nameEn: 'Air Fryer Liners, Round', category: 'فويل وورق', retail: 100, wholesale: 100, unit: 'باكو', description: 'ورق مخرّم مدور، مائة في الباكو.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: true, imagePath: 'assets/products/358.webp', sourceUrl: 'https://aladawyshop.com/product/air-fryer-paper-round/'),
    _SeedProduct(code: '418', nameAr: 'رول فوطة ممتصة للزيت', nameEn: 'Oil-Absorbing Towel Roll', category: 'فويل وورق', retail: 45, wholesale: 45, unit: 'رول', description: 'رول ورق ممتص لتصفية المقليات.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: true, imagePath: 'assets/products/418.webp', sourceUrl: 'https://aladawyshop.com/product/oil-absorbing-towel/'),
    _SeedProduct(code: '328', nameAr: 'رول استيكر رمضان ٥ متر', nameEn: 'Ramadan Sticker Roll, 5 m', category: 'فويل وورق', retail: 45, wholesale: 45, unit: 'رول', description: 'ورق استيكر مطبوع بأشكال موسمية. يُطلب بكثافة قبل رمضان.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/328.webp', sourceUrl: 'https://aladawyshop.com/product/ramadan-sticker-roll/'),
    _SeedProduct(code: '211', nameAr: 'مناديل جيب وايت', nameEn: 'Pocket Tissues, White', category: 'فويل وورق', retail: 25, wholesale: 20, unit: 'باكو', description: 'عشرة باكوات في الشريط، أبيض سادة.', minQty: 20, qtyMultiple: 10, bestSeller: false, isNew: false, imagePath: 'assets/products/211.webp', sourceUrl: 'https://aladawyshop.com/product/pocket-tissues/'),
    _SeedProduct(code: '242', nameAr: 'بكر لاصق ألوان', nameEn: 'Coloured Tape', category: 'لواصق', retail: 160, wholesale: 155, unit: 'كيلو', description: 'لاصق تغليف ملون يُباع بالكيلو.', minQty: 3, qtyMultiple: 1, bestSeller: false, isNew: false, imagePath: 'assets/products/242.webp', sourceUrl: 'https://aladawyshop.com/product/colored-tape/'),
    _SeedProduct(code: '158', nameAr: 'مسدس شمع تايواني', nameEn: 'Glue Gun, Taiwanese', category: 'لواصق', retail: 225, wholesale: 225, unit: 'قطعة', description: 'مسدس شمع ساخن للتغليف وأعمال العرض.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: false, imagePath: 'assets/products/158.webp', sourceUrl: 'https://aladawyshop.com/product/glue-gun/'),
    _SeedProduct(code: '384', nameAr: 'كيس شمع مسدس ٢٥ قطعة', nameEn: 'Glue Sticks, 25 pcs', category: 'لواصق', retail: 160, wholesale: 120, unit: 'باكو', description: 'أصابع شمع ساخن مطابقة للمسدس، خمسة وعشرون في الكيس.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/384.webp', sourceUrl: 'https://aladawyshop.com/product/glue-sticks/'),
    _SeedProduct(code: '253', nameAr: 'ولاعة غاز', nameEn: 'Gas Lighter', category: 'أدوات المطبخ', retail: 30, wholesale: 30, unit: 'قطعة', description: 'ولاعة طويلة العنق قابلة لإعادة التعبئة للبوتاجاز والشوايات.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/253.webp', sourceUrl: 'https://aladawyshop.com/product/gas-lighter/'),
    _SeedProduct(code: '396', nameAr: 'ولاعة غاز لوكس', nameEn: 'Gas Lighter, Deluxe', category: 'أدوات المطبخ', retail: 30, wholesale: 30, unit: 'قطعة', description: 'جسم أثقل، لهب قابل للضبط، ومحبس أفضل.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/396.webp', sourceUrl: 'https://aladawyshop.com/product/gas-lighter-deluxe/'),
    _SeedProduct(code: '397', nameAr: 'مصفي كبيرة', nameEn: 'Strainer, Large', category: 'أدوات المطبخ', retail: 60, wholesale: 60, unit: 'قطعة', description: 'مصفاة شبكية كبيرة مفردة.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: false, imagePath: 'assets/products/397.webp', sourceUrl: 'https://aladawyshop.com/product/large-strainer/'),
    _SeedProduct(code: '319', nameAr: 'طقم مصفي استيل كبير', nameEn: 'Steel Strainer Set, Large', category: 'أدوات المطبخ', retail: 70, wholesale: 70, unit: 'طقم', description: 'مصافي استانلس متداخلة بالمقاس الكبير.', minQty: 4, qtyMultiple: 2, bestSeller: false, isNew: false, imagePath: 'assets/products/319.webp', sourceUrl: 'https://aladawyshop.com/product/steel-strainer-set-large/'),
    _SeedProduct(code: '256', nameAr: 'طقم مصفي استيل صغير', nameEn: 'Steel Strainer Set, Small', category: 'أدوات المطبخ', retail: 55, wholesale: 55, unit: 'طقم', description: 'مصافي استانلس متداخلة بالمقاس الصغير.', minQty: 4, qtyMultiple: 2, bestSeller: false, isNew: false, imagePath: 'assets/products/256.webp', sourceUrl: 'https://aladawyshop.com/product/steel-strainer-set-small/'),
    _SeedProduct(code: '337', nameAr: 'طقم مصفي استيل ألوان', nameEn: 'Steel Strainer Set, Coloured', category: 'أدوات المطبخ', retail: 60, wholesale: 60, unit: 'طقم', description: 'طقم مصافي استانلس مطلي بألوان متنوعة.', minQty: 4, qtyMultiple: 2, bestSeller: false, isNew: true, imagePath: 'assets/products/337.webp', sourceUrl: 'https://aladawyshop.com/product/steel-strainer-set-colored/'),
    _SeedProduct(code: '45', nameAr: 'قشارة بطاطس يد خشب', nameEn: 'Peeler, Wooden Handle', category: 'أدوات المطبخ', retail: 13, wholesale: 13, unit: 'قطعة', description: 'سلاح كربوني ويد خشب مخروطة.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/45.webp', sourceUrl: 'https://aladawyshop.com/product/peeler-wood-handle/'),
    _SeedProduct(code: '122', nameAr: 'قشارة بطاطس بلاستيك لوكس', nameEn: 'Peeler, Plastic Deluxe', category: 'أدوات المطبخ', retail: 24, wholesale: 24, unit: 'قطعة', description: 'قبضة مصبوبة وسلاح استانلس دوّار.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/122.webp', sourceUrl: 'https://aladawyshop.com/product/peeler-plastic-deluxe/'),
    _SeedProduct(code: '149', nameAr: 'عصارة ليمون استانلس', nameEn: 'Lemon Squeezer, Stainless', category: 'أدوات المطبخ', retail: 45, wholesale: 45, unit: 'قطعة', description: 'عصارة استانلس بمفصل لليمون.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: false, imagePath: 'assets/products/149.webp', sourceUrl: 'https://aladawyshop.com/product/lemon-squeezer/'),
    _SeedProduct(code: '371', nameAr: 'معلقة سيليكون', nameEn: 'Silicone Spoon', category: 'أدوات المطبخ', retail: 35, wholesale: 35, unit: 'قطعة', description: 'معلقة سيليكون مقاومة للحرارة، تُباع بالقطعة.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: false, imagePath: 'assets/products/371.webp', sourceUrl: 'https://aladawyshop.com/product/silicone-spoon/'),
    _SeedProduct(code: '370', nameAr: 'طقم معالق خشب ٣×١', nameEn: 'Wooden Spoon Set, 3-in-1', category: 'أدوات المطبخ', retail: 45, wholesale: 45, unit: 'طقم', description: 'ثلاث أدوات خشب مخروطة في الطقم.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: false, imagePath: 'assets/products/370.webp', sourceUrl: 'https://aladawyshop.com/product/wooden-spoon-set/'),
    _SeedProduct(code: '334', nameAr: 'طقم كاتشب وسط', nameEn: 'Ketchup Dispenser Set, Medium', category: 'أدوات المطبخ', retail: 35, wholesale: 35, unit: 'طقم', description: 'زجاجات ضغط لتقديم الصوص على المائدة.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: false, imagePath: 'assets/products/334.webp', sourceUrl: 'https://aladawyshop.com/product/ketchup-dispenser-set/'),
    _SeedProduct(code: '409', nameAr: 'زمزمية إليجانت', nameEn: 'Elegant Water Bottle', category: 'أدوات المطبخ', retail: 35, wholesale: 35, unit: 'قطعة', description: 'زمزمية معزولة بغطاء لولبي.', minQty: 6, qtyMultiple: 3, bestSeller: false, isNew: true, imagePath: 'assets/products/409.webp', sourceUrl: 'https://aladawyshop.com/product/water-bottle-elegant/'),
    _SeedProduct(code: '332', nameAr: 'جوانتي مطبخ', nameEn: 'Kitchen Gloves', category: 'أدوات المطبخ', retail: 50, wholesale: 50, unit: 'قطعة', description: 'جوانتي مطاط مبطن للغسيل والتحضير.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/332.webp', sourceUrl: 'https://aladawyshop.com/product/kitchen-gloves/'),
    _SeedProduct(code: '263', nameAr: 'فوطة ماركات ألوان', nameEn: 'Kitchen Towels, Assorted', category: 'العناية بالمنزل', retail: 30, wholesale: 30, unit: 'قطعة', description: 'فوط قطن ماركات بألوان متنوعة.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/263.webp', sourceUrl: 'https://aladawyshop.com/product/kitchen-towels/'),
    _SeedProduct(code: '272', nameAr: 'مشبك خشب زان', nameEn: 'Beech Clothespins', category: 'العناية بالمنزل', retail: 30, wholesale: 30, unit: 'باكو', description: 'مشابك زان بزنبرك، باكو جاهز للرف.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/272.webp', sourceUrl: 'https://aladawyshop.com/product/beech-clothespins/'),
    _SeedProduct(code: '235', nameAr: 'مشبك بلاستيك', nameEn: 'Plastic Clothespins', category: 'العناية بالمنزل', retail: 17, wholesale: 17, unit: 'باكو', description: 'مشابك بلاستيك بزنبرك بألوان متنوعة.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/235.webp', sourceUrl: 'https://aladawyshop.com/product/plastic-clothespins/'),
    _SeedProduct(code: '264', nameAr: 'مشبك بطانية', nameEn: 'Blanket Clips', category: 'العناية بالمنزل', retail: 25, wholesale: 25, unit: 'باكو', description: 'مشابك كبيرة للبطاطين والغسيل الثقيل.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/264.webp', sourceUrl: 'https://aladawyshop.com/product/blanket-clips/'),
    _SeedProduct(code: '444', nameAr: 'شماعة بلاستيك لوكس', nameEn: 'Plastic Hangers, Deluxe', category: 'العناية بالمنزل', retail: 70, wholesale: 70, unit: 'باكو', description: 'شماعات مصبوبة بكتف مشكّل.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: false, imagePath: 'assets/products/444.webp', sourceUrl: 'https://aladawyshop.com/product/plastic-hanger/'),
    _SeedProduct(code: '232', nameAr: 'سلك مواعين استانلس', nameEn: 'Stainless Steel Scourer', category: 'العناية بالمنزل', retail: 6, wholesale: 5.75, unit: 'قطعة', description: 'سلك استانلس للحلل والصواني.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/232.webp', sourceUrl: 'https://aladawyshop.com/product/steel-scourer/'),
    _SeedProduct(code: '325', nameAr: 'شياطة سوداء', nameEn: 'Black Scouring Pad', category: 'العناية بالمنزل', retail: 60, wholesale: 60, unit: 'باكو', description: 'ليفة سوداء ثقيلة للاحتراق العنيد.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/325.webp', sourceUrl: 'https://aladawyshop.com/product/black-scourer/'),
    _SeedProduct(code: '448', nameAr: 'لبفة مغربي ألوان', nameEn: 'Moroccan Loofah', category: 'العناية بالمنزل', retail: 20, wholesale: 20, unit: 'قطعة', description: 'ليفة استحمام خشنة بألوان متنوعة.', minQty: 10, qtyMultiple: 5, bestSeller: false, isNew: true, imagePath: 'assets/products/448.webp', sourceUrl: 'https://aladawyshop.com/product/moroccan-loofah/'),
    _SeedProduct(code: '335', nameAr: 'هراشة خشب', nameEn: 'Wooden Scrubber', category: 'العناية بالمنزل', retail: 20, wholesale: 20, unit: 'قطعة', description: 'فرشة تنظيف خشب بشعيرات قاسية.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/335.webp', sourceUrl: 'https://aladawyshop.com/product/wooden-scrubber/'),
    _SeedProduct(code: '339', nameAr: 'مضرب ذباب', nameEn: 'Fly Swatter', category: 'العناية بالمنزل', retail: 8, wholesale: 8, unit: 'قطعة', description: 'مضرب بلاستيك مرن، يُباع بالقطعة.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/339.webp', sourceUrl: 'https://aladawyshop.com/product/fly-swatter/'),
    _SeedProduct(code: '312', nameAr: 'نفتالين بالكيس', nameEn: 'Naphthalene Balls', category: 'العناية بالمنزل', retail: 40, wholesale: 37, unit: 'باكو', description: 'كرات نفتالين معبأة للتخزين ودواليب الملابس.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/312.webp', sourceUrl: 'https://aladawyshop.com/product/naphthalene-balls/'),
    _SeedProduct(code: '262', nameAr: 'معطر جو', nameEn: 'Air Freshener', category: 'العناية بالمنزل', retail: 65, wholesale: 65, unit: 'قطعة', description: 'معطر جو بخاخ بروائح متنوعة.', minQty: 12, qtyMultiple: 6, bestSeller: false, isNew: false, imagePath: 'assets/products/262.webp', sourceUrl: 'https://aladawyshop.com/product/air-freshener/'),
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
          imagePath: Value(p.imagePath),
          bestSeller: Value(p.bestSeller),
          description: Value(p.description),
          minQty: Value(p.minQty),
          qtyMultiple: Value(p.qtyMultiple),
          isNew: Value(p.isNew),
          sourceUrl: Value(p.sourceUrl),
        ),
      );
    }
  });
  return _seedProducts.length;
}
