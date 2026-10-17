import 'package:shop_app/data/database/app_database.dart';

/// Repository contracts  abstract seams mirroring the EXACT public method
/// signatures of the concrete repositories in `repositories.dart` (B4a).
/// Row types stay the Drift row classes (`Product`/`Quote`/`QuoteItem`) —
/// decoupling them is a later phase, NOT this one.

abstract class ProductRepositoryContract {
  /// Shelf order mirrors aladawyshop.com's default (الأكثر مبيعًا first):
  /// bestSellers lead, then everything else by store code as text.
  Future<List<Product>> all();

  Future<List<Product>> byCategory(String category);

  Future<Product?> byCode(String code);

  /// SYNC-PERF: ONE scoped set-query for a batch of store codes (the quote
  /// money path resolves the whole cart in a single query instead of one
  /// `byCode` per line). Same tenant scoping BY CONSTRUCTION (`_scoped()`).
  /// Empty input short-circuits  no db hit.
  Future<List<Product>> byCodes(List<String> codes);

  Future<int> count();
}

abstract class QuoteRepositoryContract {
  Future<List<Quote>> all();

  Future<Quote?> byId(String id);

  /// SHOP-PERF P1: windowed history  ONE newest-first page of [limit]
  /// quotes, strictly BEFORE the composite cursor `(createdAt, id)` when
  /// given. Same total-order lesson as the sync pull cursor (sync_pull.dart
  /// / chat paging): `createdAt` alone is not unique  a batch of same-ms
  /// submissions would skip or duplicate rows across page boundaries, so
  /// the tie breaks on the id. `page(limit: n + 1)` is the has-more probe.
  Future<List<Quote>> page({
    required int limit,
    int? beforeCreatedAtMs,
    String? beforeId,
  });

  /// B11-7: distinct non-blank customer names, NEWEST quote first  the
  /// quote page's recent-customer suggestions. The implementation bounds
  /// the read (SQL GROUP BY + LIMIT), so this is never a full-table scan.
  Future<List<String>> distinctCustomerNames();

  /// SHOP-PERF: the newest [limit] quote ids for the lifecycle refresh 
  /// ids only (no row bodies), tenant-scoped, newest first. Keeps the
  /// PostgREST `id=in.(...)` filter bounded.
  Future<List<String>> recentQuoteIds({required int limit});

  /// QUOTES-LIFECYCLE (R2): persists server lifecycle statuses onto the local
  /// rows  ONLY ids present in [statuses]; rows the server did not return
  /// (incl. outbox `failed` rows whose server row may not exist) stay
  /// untouched. Status values are pre-filtered by [QuoteLifecycleService];
  /// this method trusts them. Never touches the outbox table.
  Future<void> writeServerStatuses(Map<String, String> statuses);
}

abstract class QuoteItemRepositoryContract {
  Future<String> add({
    required String quoteId,
    required String productId,
    required int qty,
    required double priceSnapshot,
  });

  Future<List<QuoteItem>> byQuote(String quoteId);

  /// Every quote item for the company  the batched input for list pages
  /// (TASK 34-P2: history groups this in memory instead of 1 query/quote).
  Future<List<QuoteItem>> all();

  /// SHOP-PERF P1: the batched input for ONE history window  items of ONLY
  /// the loaded quotes via a single `IN` query (the same batched shape the
  /// outbox read in [resolveQuoteSyncStates] uses). Empty ids = empty page.
  Future<List<QuoteItem>> byQuotes(List<String> quoteIds);
}
