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
