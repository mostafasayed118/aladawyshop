// Mock data for pack_app — extracted from aladawypack.com (2026-09-29,
// owner-consented mirror; provenance docs/aladawypack-analysis.md).
// Images are the site's own webp assets; bundling (offline-first, like
// shop_app D1) is a separate approved task — until then load via network.
//
// The 15-format catalogue (site order). Split out of mock_data.dart (TASK 35).

import '../domain/pack_models.dart';

const _site = 'https://aladawypack.com';
String _productImage(String slug) =>
    '$_site/wp-content/uploads/2026/09/$slug.webp';

/// The 15-format catalogue (site order).
final products = <PackProduct>[
  PackProduct(
    slug: 'flexible-rolls',
    nameAr: 'رولات مرنة',
    nameEn: 'Flexible rolls',
    descAr: 'لامينيت متعدد الطبقات على الرول — جاهز لخط التعبئة لديك.',
    descEn:
        'Multi-layer laminate on the reel — ready for your form-fill-seal line.',
    category: ProductCategory.rolls,
    imageUrl: _productImage('flexible-rolls'),
    layers: '1–5',
    colors: '10+',
  ),
  PackProduct(
    slug: 'plastic-and-paper-bags',
    nameAr: 'أكياس بلاستيك وورق',
    nameEn: 'Plastic & paper bags',
    descAr: 'أكياس مطبوعة بلاستيك أو ورق لامينيت للتجارة وخدمة الأغذية.',
    descEn:
        'Printed bags in plastic film or paper laminate for retail and food service.',
    category: ProductCategory.bags,
    imageUrl: _productImage('plastic-and-paper-bags'),
    layers: '2–4',
    colors: '10+',
    finish: 'gloss · matte · spot',
  ),
  PackProduct(
    slug: 'plastic-t-shirt-bag',
    nameAr: 'كيس تي شيرت',
    nameEn: 'T-shirt bag',
    descAr: 'أكياس سوبر ماركت بمقبض vest من HDPE أو LDPE، مطبوعة حتى 6 ألوان.',
    descEn:
        'HDPE or LDPE vest-handle carriers for supermarkets, printed to six colours.',
    category: ProductCategory.bags,
    imageUrl: _productImage('plastic-t-shirt-bag'),
    materials: 'HDPE · LDPE',
    colors: '6+',
  ),
  PackProduct(
    slug: 'soft-handle-bag',
    nameAr: 'كيس بمقبض ناعم',
    nameEn: 'Soft handle bag',
    descAr: 'حلقة ناعمة ملحومة لا تجرح اليد — خيار التجارة والملابس الفاخرة.',
    descEn:
        'A premium carrier with a soft welded loop handle — apparel and specialty retail.',
    category: ProductCategory.bags,
    imageUrl: _productImage('soft-handle-bag'),
    materials: 'LDPE · LLDPE',
    colors: '10+',
    finish: 'gloss · matte',
  ),
  PackProduct(
    slug: 'loop-handle-bag',
    nameAr: 'كيس بمقبض حلقي',
    nameEn: 'Loop handle bag',
    descAr: 'مقبض patch معزز للأحمال التقيلة، من LDPE أو PET.',
    descEn: 'A reinforced patch-and-loop handle bag for heavier retail loads.',
    category: ProductCategory.bags,
    imageUrl: _productImage('loop-handle-bag'),
    materials: 'LDPE · PET',
    colors: '10+',
  ),
  PackProduct(
    slug: 'stand-up-pouch',
    nameAr: 'كيس واقف',
    nameEn: 'Stand-up pouch',
    descAr: 'دويباك واقف على الرف وحده — الافتراضي للصوص والسناكس والقهوة.',
    descEn:
        'A gusseted doypack that stands unaided — the default for sauces, snacks, coffee.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('stand-up-pouch'),
    layers: '3–4',
    materials: 'PET · ALU · LDPE',
    colors: '10+',
  ),
  PackProduct(
    slug: 'stand-up-pouch-with-zipper',
    nameAr: 'كيس واقف بسحّاب',
    nameEn: 'Stand-up pouch with zipper',
    descAr: 'دويباك بسحّاب press-to-close — لكل حاجة العميل مش بيكملها في مرة.',
    descEn:
        'The doypack with an integral press-to-close zipper — resealable after opening.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('stand-up-pouch-with-zipper'),
    layers: '3–4',
    closure: 'press-to-close',
    colors: '10+',
  ),
  PackProduct(
    slug: 'box-bag-with-pocket-zipper',
    nameAr: 'كيس بوكس بسحّاب جيبي',
    nameEn: 'Box bag with pocket zipper',
    descAr:
        'قاع مسطح أو بوكس بخمسة أوجه طباعة وسحّاب جيبي — الشكل الفاخر للقهوة والرز.',
    descEn:
        'Flat- or box-bottom pouch with five printable panels and a pocket zipper.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('box-bag-with-pocket-zipper'),
    layers: '3–4',
    closure: 'pocket zipper',
    finish: 'matte · spot',
  ),
  PackProduct(
    slug: 'three-side-bag-with-zipper',
    nameAr: 'كيس ثلاثي الغلق بسحّاب',
    nameEn: 'Three side seal bag with zipper',
    descAr: 'بوش flat بثلاث حواف مسدولة وسحّاب — اقتصادي في الفيلم والرف.',
    descEn: 'A flat three-edge-sealed pouch with a press-to-close zipper.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('three-side-bag-with-zipper'),
    layers: '2–3',
    closure: 'press-to-close',
  ),
  PackProduct(
    slug: 'die-cut-bag',
    nameAr: 'كيس مقصوص',
    nameEn: 'Die cut bag',
    descAr: 'مقبض مقصوص من الكيس نفسه — الحامل الحديث النظيف للتجارة.',
    descEn: 'A punched-handle carrier with no applied handle to delaminate.',
    category: ProductCategory.bags,
    imageUrl: _productImage('die-cut-bag'),
    materials: 'LDPE · HDPE',
    colors: '10+',
  ),
  PackProduct(
    slug: 'center-seal-bag',
    nameAr: 'كيس غلق وسطي',
    nameEn: 'Centre seal bag',
    descAr:
        'كيس pillow بخياطة خلفية — الأسرع على خط التعبئة الرأسي والأرخص وحدة.',
    descEn:
        'The back-seam pillow bag — fastest on a vertical filling line, cheapest per unit.',
    category: ProductCategory.bags,
    imageUrl: _productImage('center-seal-bag'),
    layers: '1–3',
    colors: '10+',
  ),
  PackProduct(
    slug: 'slider-zipper-lock-bag',
    nameAr: 'كيس بسحّاب سلايدر',
    nameEn: 'Slider zipper lock bag',
    descAr:
        'غلق بمسطرة منزلقة أسهل في الفتح — شكل المجمّدات والمنتجات الطازجة.',
    descEn:
        'Closed by a moulded slider — easier to open, obviously resealed; frozen and fresh.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('slider-zipper-lock-bag'),
    closure: 'slider',
    materials: 'PET · LDPE',
  ),
  PackProduct(
    slug: 'courier-bag',
    nameAr: 'كيس شحن (كوريير)',
    nameEn: 'Courier bag',
    descAr:
        'مابل LDPE co-ex بطبعة معتمة وشريط غلق دائم، بجيب مستندات عند الطلب.',
    descEn:
        'Co-extruded LDPE mailers, permanent tape closure, opaque wall, doc pouch on request.',
    category: ProductCategory.bags,
    imageUrl: _productImage('courier-bag'),
    materials: 'LDPE · co-ex',
    closure: 'permanent tape',
  ),
  PackProduct(
    slug: 'spout-pouch',
    nameAr: 'كيس بصنبور',
    nameEn: 'Spout pouch',
    descAr:
        'كيس واقف بصنبور وغطاء — للعصير والصوص والمنظفات السائلة؛ أخف من الزجاجة.',
    descEn:
        'A stand-up pouch with a welded spout and screw cap — juice, sauce, liquid detergent.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('spout-pouch'),
    layers: '3–4',
    closure: 'spout + cap',
    materials: 'PET · ALU · LDPE',
  ),
  PackProduct(
    slug: 'ice-cream-cone',
    nameAr: 'غلاف كون الآيس كريم',
    nameEn: 'Ice-cream cone sleeve',
    descAr: 'أكمام BOPP أو ورق من خط مخصص، معتمدة للتماس الغذائي ISO 22000.',
    descEn:
        'Printed BOPP or paper cone sleeves, food-contact certified under ISO 22000.',
    category: ProductCategory.specialty,
    imageUrl: _productImage('ice-cream-cone'),
    materials: 'BOPP · paper',
    colors: '10+',
  ),
];
