// ARCH-1 B1 (2026-10-16, design cite: ARCH-1 Option B1): strategy tail split
// out of shared/data/pricing.dart  verbatim move, zero code changes.
import 'package:shop_app/data/database/app_database.dart';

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
