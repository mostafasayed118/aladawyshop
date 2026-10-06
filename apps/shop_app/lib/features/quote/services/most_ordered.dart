import 'package:shop_app/data/database/app_database.dart';

/// CATALOG-UX round 10 (B10-4): one "most ordered" entry — the shelf row
/// plus how many units the worker's history has carried.
class MostOrderedEntry {
  final Product product;
  final int totalQty;

  const MostOrderedEntry({required this.product, required this.totalQty});
}

/// Pure aggregation over quote history: per-product TOTAL QTY across
/// recent, ACTIVE quotes, ranked descending. B11-4: CANCELLED quotes are
/// excluded (a cancelled order is not a preference) and the window is the
/// LAST 30 DAYS (recent behavior, not lifetime archaeology). Quote items
/// reference the LOCAL product id (never the store code) — the shelf map is
/// keyed by `p.id` accordingly. Products with no surviving shelf row
/// (deleted/renamed) drop out.
List<MostOrderedEntry> mostOrderedProducts({
  required List<Quote> quotes,
  required List<QuoteItem> items,
  required Map<String, Product> shelf,
  int limit = 3,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final windowStart = clock
      .subtract(const Duration(days: 30))
      .millisecondsSinceEpoch;
  final eligibleIds = {
    for (final q in quotes)
      if (q.status != 'cancelled' && q.createdAt >= windowStart) q.id,
  };
  final totals = <String, int>{};
  for (final i in items) {
    if (!eligibleIds.contains(i.quoteId)) continue;
    totals[i.productId] = (totals[i.productId] ?? 0) + i.qty;
  }
  final ranked = totals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return [
    for (final e in ranked)
      if (shelf[e.key] != null)
        MostOrderedEntry(product: shelf[e.key]!, totalQty: e.value),
  ].take(limit).toList();
}
