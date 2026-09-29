import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';

/// Domain repositories — tenant filter comes from the injected
/// [CompanyConfig] BY CONSTRUCTION (every query filters `company_id`),
/// never by caller discipline (multitenancy.md §5).

class ProductRepository {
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
  Future<List<Product>> all() => (_scoped()
        ..orderBy([
              (t) => OrderingTerm(expression: t.bestSeller, mode: OrderingMode.desc),
              (t) => OrderingTerm(expression: t.code),
            ]))
      .get();

  Future<List<Product>> byCategory(String category) => (_scoped()
        ..where((t) => t.category.equals(category)))
      .get();

  Future<Product?> byCode(String code) => (_scoped()
        ..where((t) => t.code.equals(code)))
      .getSingleOrNull();

  Future<int> count() async {
    final expr = db.products.id.count();
    final row = await (db.selectOnly(db.products)
          ..where(db.products.companyId.equals(company.companyId))
          ..addColumns([expr]))
        .map((r) => r.read(expr))
        .getSingleOrNull();
    return row ?? 0;
  }
}

class QuoteRepository {
  final AppDatabase db;
  final CompanyConfig company;
  final String Function() _newId;
  QuoteRepository({required this.db, required this.company, String Function()? newId})
      : _newId = newId ?? const Uuid().v4;

  /// T7: draft shell only — items, totals and lifecycle grow in T9.
  Future<String> createDraft() async {
    final id = _newId();
    await db.into(db.quotes).insert(QuotesCompanion.insert(
          id: id,
          companyId: company.companyId,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ));
    return id;
  }

  Future<List<Quote>> all() => (db.select(db.quotes)
        ..where((t) => t.companyId.equals(company.companyId)))
      .get();

  Future<Quote?> byId(String id) => (db.select(db.quotes)
        ..where((t) => t.companyId.equals(company.companyId) & t.id.equals(id)))
      .getSingleOrNull();
}

class QuoteItemRepository {
  final AppDatabase db;
  final CompanyConfig company;
  final String Function() _newId;
  QuoteItemRepository({required this.db, required this.company, String Function()? newId})
      : _newId = newId ?? const Uuid().v4;

  Future<String> add({
    required String quoteId,
    required String productId,
    required int qty,
    required double priceSnapshot,
  }) async {
    final id = _newId();
    await db.into(db.quoteItems).insert(QuoteItemsCompanion.insert(
          id: id,
          companyId: company.companyId,
          quoteId: quoteId,
          productId: productId,
          qty: Value(qty),
          priceSnapshot: priceSnapshot,
        ));
    return id;
  }

  Future<List<QuoteItem>> byQuote(String quoteId) => (db.select(db.quoteItems)
        ..where((t) => t.companyId.equals(company.companyId) & t.quoteId.equals(quoteId)))
      .get();
}
