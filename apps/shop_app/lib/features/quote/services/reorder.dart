import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/services/cart_line.dart';
import 'package:shop_app/features/quote/services/quantity_rules.dart';

/// CATALOG-UX round 5/6: shared re-order math  a past quote's lines go
/// back into the cart against the CURRENT shelf (fresh prices at submit;
/// snapshots stay frozen on the paper). Items that left the shelf are
/// skipped, never fail; quantities re-snap to the item's CURRENT floors
/// (minQty/qtyMultiple may have moved since the quote was made).
///
/// SHOP-DIP-2: returns the rebuilt [CartLine]s instead of touching a cubit —
/// the caller (a page) feeds them to the cart, so this service stays free
/// of presentation imports.
///
/// [shelf] must be keyed by the LOCAL product id (quote items reference
/// `products.id`, not the store code). Returns the lines that landed.
List<CartLine> reorderQuoteLines({
  required List<QuoteItem> items,
  required Map<String, Product> shelf,
}) {
  final lines = <CartLine>[];
  for (final i in items) {
    final p = shelf[i.productId];
    if (p == null) continue; // left the shelf  skip, not fail
    final qty = clampQty(
      i.qty,
      minQty: p.minQty,
      qtyMultiple: p.qtyMultiple,
    );
    // E4-PERLINE: the stored line tier re-stamps the rebuilt line
    // (null-safe  legacy rows restore unstamped, strategy-driven).
    lines.add(
      CartLine(product: p, qty: qty, tier: QuoteTier.tryParse(i.tier)),
    );
  }
  return lines;
}
