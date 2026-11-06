import 'package:drift/drift.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/shared/data/most_ordered.dart';

/// SHOP-PERF P4 (audit#5 seam): the most-ordered orchestration lives HERE,
/// not in the catalog widget  pages read through a seam (TASK 34-P5 rule:
/// "pages never touch `sl<Repository>` directly"). The widget hands in the
/// shelf join because that read is sanctioned ONLY through CatalogCubit
/// (a widget-tree concern a service cannot reach); the quote-history reads
/// and the ranking math are service-owned.
class MostOrderedQuery {
  final QuoteRepository quotes;
  final QuoteItemRepository items;

  const MostOrderedQuery({required this.quotes, required this.items});

  /// NO behavior change: same read order, same [mostOrderedProducts] math,
  /// same B11-4 filters (cancelled + older-than-30-days excluded).
  ///
  /// Q-FIX-21: the B11-4 filters (30-day window + non-cancelled) plus the
  /// tenant scope now run in the DRIFT WHERE-CLAUSES (they used to filter
  /// in-memory over the FULL quotes+items tables on every call); the pure
  /// [mostOrderedProducts] still owns the ranking math, fed with only the
  /// eligible rows. `createdAt` is epoch-ms INT  the window compares ints
  /// (pdfDate precedent). The SQL window is computed BEFORE the pure
  /// function's own re-check, so the in-memory filter sees a superset and
  /// stays the last word  result identical for any input. Full typed rows
  /// are selected (not a column projection) so the pure function's frozen
  /// signature stays byte-identical.
  Future<List<MostOrderedEntry>> load({
    required Map<String, Product> shelf,
  }) async {
    final db = quotes.db;
    final windowStart = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    final quotesQuery = db.select(db.quotes)
      ..where(
        (t) =>
            t.companyId.equals(quotes.company.companyId) &
            t.status.equals('cancelled').not() &
            t.createdAt.isBiggerOrEqualValue(windowStart),
      );
    final eligible = await quotesQuery.get();
    if (eligible.isEmpty) return const [];
    // Chunk the IN-list: SQLite caps bound variables at 999, so an
    // unbounded `isIn(eligible)` throws once >~999 eligible quotes exist
    // in the 30-day window. 500 keeps every query comfortably under the cap.
    final rows = <QuoteItem>[];
    for (var start = 0; start < eligible.length; start += 500) {
      final end = (start + 500).clamp(0, eligible.length);
      final chunkIds = [for (final q in eligible.sublist(start, end)) q.id];
      final chunkQuery = db.select(db.quoteItems)
        ..where(
          (t) =>
              t.companyId.equals(items.company.companyId) &
              t.quoteId.isIn(chunkIds),
        );
      rows.addAll(await chunkQuery.get());
    }
    return mostOrderedProducts(quotes: eligible, items: rows, shelf: shelf);
  }
}
