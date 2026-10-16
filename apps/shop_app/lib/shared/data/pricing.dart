import 'package:shop_app/data/database/app_database.dart';

final RegExp _thousandsGrouping = RegExp(r'\B(?=(\d{3})+(?!\d))');
final RegExp _trailingZeros = RegExp(r'0+$');

// ── Business rules shared with the website (pure, mirrors aladawy-core
//    Catalog/Pricing + Support/Money::format; source of truth:
//    aladawy-shop-flutter-handoff aladawy_components.dart:12-38). ──────────

/// The 3-state tier shape: wholesale empty → retail only ("wholesale price
/// on request"); wholesale == retail → one price; wholesale < retail → the
/// customer chooses a tier.
enum PricingShape { choice, single, retailOnly }

PricingShape pricingShape(num retail, num? wholesale) {
  if (wholesale == null) return PricingShape.retailOnly;
  return wholesale < retail ? PricingShape.choice : PricingShape.single;
}

/// "1,200" / "5.75"  Latin digits in BOTH languages, up to 2 decimals,
/// trailing zeros dropped.
String formatMoney(num value) {
  final fixed = (value * 100).round() / 100;
  final parts = fixed.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(_thousandsGrouping, (_) => ',');
  final frac = parts[1].replaceAll(_trailingZeros, '');
  return frac.isEmpty ? whole : '$whole.$frac';
}

/// A quantity is valid when ≥ MOQ, ≤ 1,000,000 and a multiple of step
/// (the MOQ is itself a multiple of step).
bool isValidQuantity(int qty, int moq, int step) {
  final s = step < 1 ? 1 : step;
  return qty >= (moq < 1 ? 1 : moq) && qty <= 1000000 && qty % s == 0;
}

/// Pricing strategy (mirrors aladawyshop.com: same store code, two tiers).
/// Pure functions over the loaded rows  switching tiers never reloads.
abstract class PriceStrategy {
  double price(Product p);
}

class RetailStrategy implements PriceStrategy {
  @override
  double price(Product p) => p.retailPrice;
}

class WholesaleStrategy implements PriceStrategy {
  @override
  double price(Product p) => p.wholesalePrice ?? p.retailPrice;
}

/// Wholesale-tier membership, DERIVED  never a stored column.
///
/// A stored `is_wholesale_item` flag would be a second source of truth that
/// silently rots: 19 of the 53 real items carry a true wholesale tier today,
/// but prices move, and a stale flag would show a "wholesale" badge on an
/// item whose two tiers are equal. Deriving it instead keeps the badge, the
/// card icon and the detail page on ONE rule with no migration to run and no
/// rows to hand-mark.
///
/// The rule is strictly `<`: an item priced the same at both tiers (fóil
/// 60/60  a real row on the shelf) has no wholesale ADVANTAGE, so it is not
/// a wholesale item. That is exactly the rule the UI already used inline
/// (product_card / product_detail_page, T2); this extension is where it now
/// lives so the next screen cannot drift from it.
extension ProductWholesale on Product {
  bool get isWholesaleItem =>
      wholesalePrice != null && wholesalePrice! < retailPrice;

  /// CATALOG-UX round 2: the tier advantage as a ROUNDED percent  0 when
  /// the item has no real tier or the fold is below 1% (fóil 60/60). One
  /// rule for the card pill and the detail line, derived like the badge.
  int get savingsPercent {
    final w = wholesalePrice;
    if (w == null || retailPrice <= 0 || w >= retailPrice) return 0;
    return (((retailPrice - w) / retailPrice) * 100).round();
  }
}
