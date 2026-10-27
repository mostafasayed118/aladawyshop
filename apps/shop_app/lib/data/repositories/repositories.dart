import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repository_contracts.dart';

/// Domain repositories  tenant filter comes from the injected
/// [CompanyConfig] BY CONSTRUCTION (every query filters `company_id`),
/// never by caller discipline (multitenancy.md §5).

class ProductRepository implements ProductRepositoryContract {
  final AppDatabase db;
  final CompanyConfig company;
  ProductRepository({required this.db, required this.company});

  SimpleSelectStatement<$ProductsTable, Product> _scoped() {
    final query = db.select(db.products)
      ..where((t) => t.companyId.equals(company.companyId));
    return query;
  }

  /// Shelf order mirrors aladawyshop.com's default (الأكثر مبيعًا first):
  /// bestSellers lead, then everything else by store code as text.
  @override
  Future<List<Product>> all() =>
      (_scoped()..orderBy([
            (t) =>
                OrderingTerm(expression: t.bestSeller, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.code),
          ]))
          .get();

  @override
  Future<List<Product>> byCategory(String category) =>
      (_scoped()..where((t) => t.category.equals(category))).get();

  @override
  Future<Product?> byCode(String code) =>
      (_scoped()..where((t) => t.code.equals(code))).getSingleOrNull();

  /// SYNC-PERF: ONE scoped set-query for a batch of store codes (the quote
  /// money path resolves the whole cart in a single query instead of one
  /// `byCode` per line). Same tenant scoping BY CONSTRUCTION (`_scoped()`).
  /// Empty input short-circuits  no db hit.
  @override
  Future<List<Product>> byCodes(List<String> codes) async {
    if (codes.isEmpty) return const [];
    return (_scoped()..where((t) => t.code.isIn(codes))).get();
  }

  @override
  Future<int> count() async {
    final expr = db.products.id.count();
    final row =
        await (db.selectOnly(db.products)
              ..where(db.products.companyId.equals(company.companyId))
              ..addColumns([expr]))
            .map((r) => r.read(expr))
            .getSingleOrNull();
    return row ?? 0;
  }
}

class QuoteRepository implements QuoteRepositoryContract {
  final AppDatabase db;
  final CompanyConfig company;
  QuoteRepository({required this.db, required this.company});

  /// Autocomplete cap: suggestions are a bounded UI aid, never a full read.
  static const _customerSuggestionLimit = 50;

  @override
  Future<List<Quote>> all() =>
      (db.select(
              db.quotes,
              // B11-7: newest first  the recent-customer autocomplete ranks by recency.
            )
            ..where((t) => t.companyId.equals(company.companyId))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();

  @override
  Future<Quote?> byId(String id) =>
      (db.select(db.quotes)..where(
            (t) => t.companyId.equals(company.companyId) & t.id.equals(id),
          ))
          .getSingleOrNull();

  /// SHOP-PERF P1: windowed history  ONE newest-first page of [limit]
  /// quotes, strictly BEFORE the composite cursor `(createdAt, id)` when
  /// given. Same total-order lesson as the sync pull cursor (sync_pull.dart
  /// / chat paging): `createdAt` alone is not unique  a batch of same-ms
  /// submissions would skip or duplicate rows across page boundaries, so
  /// the tie breaks on the id. `page(limit: n + 1)` is the has-more probe.
  @override
  Future<List<Quote>> page({
    required int limit,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) {
    final hasCursor = beforeCreatedAtMs != null && beforeId != null;
    return (db.select(db.quotes)
          ..where(
            (t) => hasCursor
                ? t.companyId.equals(company.companyId) &
                      (t.createdAt.isSmallerThanValue(beforeCreatedAtMs) |
                          (t.createdAt.equals(beforeCreatedAtMs) &
                              t.id.isSmallerThanValue(beforeId)))
                : t.companyId.equals(company.companyId),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(limit))
        .get();
  }

  /// SHOP-PERF: the newest [limit] quote ids for the lifecycle refresh 
  /// ids only (no row bodies), tenant-scoped, newest first. Keeps the
  /// PostgREST `id=in.(...)` filter bounded.
  @override
  Future<List<String>> recentQuoteIds({required int limit}) async {
    final rows =
        await (db.selectOnly(db.quotes)
              ..addColumns([db.quotes.id])
              ..where(db.quotes.companyId.equals(company.companyId))
              ..orderBy([
                OrderingTerm.desc(db.quotes.createdAt),
                OrderingTerm.desc(db.quotes.id),
              ])
              ..limit(limit))
            .get();
    return [for (final r in rows) r.read(db.quotes.id)!];
  }

  /// B11-7: distinct non-blank customer names, NEWEST quote first  the
  /// quote page's recent-customer suggestions. SQL GROUP BY + LIMIT keeps
  /// the read bounded; the trim-dedup only covers legacy spaced duplicates.
  @override
  Future<List<String>> distinctCustomerNames() async {
    final newest = db.quotes.createdAt.max();
    final rows =
        await (db.selectOnly(db.quotes)
              ..addColumns([db.quotes.customerName, newest])
              ..where(
                db.quotes.companyId.equals(company.companyId) &
                    db.quotes.customerName.isNotNull(),
              )
              ..groupBy([db.quotes.customerName])
              ..orderBy([
                OrderingTerm.desc(newest),
                OrderingTerm.desc(db.quotes.id.max()),
              ])
              ..limit(_customerSuggestionLimit * 2))
            .get();
    final seen = <String>{};
    final names = <String>[];
    for (final row in rows) {
      final name = row.read(db.quotes.customerName)?.trim();
      if (name == null || name.isEmpty || !seen.add(name)) continue;
      names.add(name);
      if (names.length == _customerSuggestionLimit) break;
    }
    return names;
  }

  /// QUOTES-LIFECYCLE (R2): persists server lifecycle statuses onto the local
  /// rows  ONLY ids present in [statuses]; rows the server did not return
  /// (incl. outbox `failed` rows whose server row may not exist) stay
  /// untouched. Status values are pre-filtered by [QuoteLifecycleService];
  /// this method trusts them. Never touches the outbox table.
  @override
  Future<void> writeServerStatuses(Map<String, String> statuses) async {
    if (statuses.isEmpty) return;
    // FIX-2 T-B: the N+1 loop-UPDATE runs as ONE drift batch (single
    // transaction, per-row `company + id` WHERE preserved  only ids present
    // in [statuses] are written; rows the server did not return, and the
    // outbox table, stay untouched).
    await db.batch((batch) {
      for (final e in statuses.entries) {
        batch.update(
          db.quotes,
          QuotesCompanion(status: Value(e.value)),
          where: (t) =>
              t.companyId.equals(company.companyId) & t.id.equals(e.key),
        );
      }
    });
  }
}

class QuoteItemRepository implements QuoteItemRepositoryContract {
  final AppDatabase db;
  final CompanyConfig company;
  final String Function() _newId;
  QuoteItemRepository({
    required this.db,
    required this.company,
    String Function()? newId,
  }) : _newId = newId ?? const Uuid().v4;

  @override
  Future<String> add({
    required String quoteId,
    required String productId,
    required int qty,
    required double priceSnapshot,
  }) async {
    final id = _newId();
    await db
        .into(db.quoteItems)
        .insert(
          QuoteItemsCompanion.insert(
            id: id,
            companyId: company.companyId,
            quoteId: quoteId,
            productId: productId,
            qty: Value(qty),
            priceSnapshot: priceSnapshot,
          ),
        );
    return id;
  }

  @override
  Future<List<QuoteItem>> byQuote(String quoteId) =>
      (db.select(db.quoteItems)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.quoteId.equals(quoteId),
          ))
          .get();

  /// Every quote item for the company  the batched input for list pages
  /// (TASK 34-P2: history groups this in memory instead of 1 query/quote).
  @override
  Future<List<QuoteItem>> all() => (db.select(
    db.quoteItems,
  )..where((t) => t.companyId.equals(company.companyId))).get();

  /// SHOP-PERF P1: the batched input for ONE history window  items of ONLY
  /// the loaded quotes via a single `IN` query (the same batched shape the
  /// outbox read in [resolveQuoteSyncStates] uses). Empty ids = empty page.
  @override
  Future<List<QuoteItem>> byQuotes(List<String> quoteIds) {
    if (quoteIds.isEmpty) return Future.value(const []);
    return (db.select(db.quoteItems)..where(
          (t) =>
              t.companyId.equals(company.companyId) & t.quoteId.isIn(quoteIds),
        ))
        .get();
  }
}
