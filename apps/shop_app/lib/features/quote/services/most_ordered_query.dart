import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/most_ordered.dart';

/// SHOP-PERF P4 (audit#5 seam): the most-ordered orchestration lives HERE,
/// not in the catalog widget — pages read through a seam (TASK 34-P5 rule:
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
  Future<List<MostOrderedEntry>> load({
    required Map<String, Product> shelf,
  }) async {
    final items = await this.items.all();
    final quotes = await this.quotes.all();
    return mostOrderedProducts(quotes: quotes, items: items, shelf: shelf);
  }
}
