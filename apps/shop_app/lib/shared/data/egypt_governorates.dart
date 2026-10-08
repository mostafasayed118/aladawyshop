// SHOP-F1 CHECKOUT — Egypt's 27 governorates, official order, AR/EN display
// pairs. The checkout governorate dropdown's single source (handoff README
// §8 row 12: "governorate (Egypt's governorates)"). Data only: no UI, no
// l10n machinery — place names are proper nouns rendered by locale.
//
// Pair shape mirrors the identity option record ({key, ar, en} display
// convention of W3-DATA options_json): `ar` renders under Arabic
// directionality, `en` otherwise.
library;

/// One governorate display pair.
typedef ShopGovernorate = ({String ar, String en});

/// Egypt's 27 governorates (constitutionally fixed set), Cairo first
/// (the site's own dropdown order).
const List<ShopGovernorate> kEgyptGovernorates = <ShopGovernorate>[
  (ar: 'القاهرة', en: 'Cairo'),
  (ar: 'الجيزة', en: 'Giza'),
  (ar: 'الإسكندرية', en: 'Alexandria'),
  (ar: 'القليوبية', en: 'Qalyubia'),
  (ar: 'بورسعيد', en: 'Port Said'),
  (ar: 'السويس', en: 'Suez'),
  (ar: 'دمياط', en: 'Damietta'),
  (ar: 'الدقهلية', en: 'Dakahlia'),
  (ar: 'الشرقية', en: 'Sharqia'),
  (ar: 'المنوفية', en: 'Monufia'),
  (ar: 'الغربية', en: 'Gharbia'),
  (ar: 'البحيرة', en: 'Beheira'),
  (ar: 'كفر الشيخ', en: 'Kafr El Sheikh'),
  (ar: 'الإسماعيلية', en: 'Ismailia'),
  (ar: 'الفيوم', en: 'Faiyum'),
  (ar: 'بني سويف', en: 'Beni Suef'),
  (ar: 'المنيا', en: 'Minya'),
  (ar: 'أسيوط', en: 'Asyut'),
  (ar: 'سوهاج', en: 'Sohag'),
  (ar: 'قنا', en: 'Qena'),
  (ar: 'الأقصر', en: 'Luxor'),
  (ar: 'أسوان', en: 'Aswan'),
  (ar: 'البحر الأحمر', en: 'Red Sea'),
  (ar: 'الوادي الجديد', en: 'New Valley'),
  (ar: 'مطروح', en: 'Matrouh'),
  (ar: 'شمال سيناء', en: 'North Sinai'),
  (ar: 'جنوب سيناء', en: 'South Sinai'),
];
