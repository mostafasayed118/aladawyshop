import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/most_ordered.dart';
import 'package:shop_app/features/quote/services/most_ordered_query.dart';

/// Q-FIX-21: the where-clause push in [MostOrderedQuery.load] must be
/// RESULT-IDENTICAL to the old full-scan path (repo.all() for BOTH tables +
/// the pure [mostOrderedProducts] doing the B11-4 filtering). Old-vs-new
/// parity on a seeded in-memory db: cancelled quotes, out-of-window quotes,
/// tied totals (first-seen tiebreak) and items of ineligible quotes.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late QuoteRepository quotesRepo;
  late QuoteItemRepository itemsRepo;
  late Map<String, Product> shelf;

  Future<int> insertQuote(
    String id, {
    required DateTime createdAt,
    String status = 'sent',
  }) {
    return db
        .into(db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: id,
            companyId: supplies.companyId,
            status: Value(status),
            createdAt: createdAt.millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> insertItem(
    String quoteId,
    String productId,
    int qty,
  ) => db
      .into(db.quoteItems)
      .insert(
        QuoteItemsCompanion.insert(
          id: 'item-$quoteId-$productId',
          companyId: supplies.companyId,
          quoteId: quoteId,
          productId: productId,
          qty: Value(qty),
          priceSnapshot: 1,
        ),
      );

  /// The OLD read path, inlined verbatim (full scans + pure filter).
  Future<List<MostOrderedEntry>> oldLoad() async {
    final items = await itemsRepo.all();
    final quotes = await quotesRepo.all();
    return mostOrderedProducts(quotes: quotes, items: items, shelf: shelf);
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    quotesRepo = QuoteRepository(db: db, company: supplies);
    itemsRepo = QuoteItemRepository(db: db, company: supplies);
    shelf = {
      for (final p in await ProductRepository(
        db: db,
        company: supplies,
      ).all())
        p.id: p,
    };
  });

  tearDown(() => db.close());

  test('parity: mixed cancelled / out-of-window / recent history', () async {
    final p229 = shelf.values.firstWhere((p) => p.code == '229');
    final p136 = shelf.values.firstWhere((p) => p.code == '136');
    final p59 = shelf.values.firstWhere((p) => p.code == '59');
    final now = DateTime.now();

    // Recent ACTIVE quotes  the only eligible rows.
    final q1 = 'q-recent-1';
    await insertQuote(q1, createdAt: now.subtract(const Duration(hours: 2)));
    await insertItem(q1, p229.id, 24);
    await insertItem(q1, p136.id, 10);
    final q2 = 'q-recent-2';
    await insertQuote(q2, createdAt: now.subtract(const Duration(days: 1)));
    await insertItem(q2, p229.id, 6);
    await insertItem(q2, p59.id, 4);
    // Cancelled RECENT  excluded (a cancelled order is not a preference).
    final q3 = 'q-cancelled';
    await insertQuote(
      q3,
      createdAt: now.subtract(const Duration(hours: 3)),
      status: 'cancelled',
    );
    await insertItem(q3, p136.id, 500);
    // Active but 40 days old  outside the 30-day window.
    final q4 = 'q-old';
    await insertQuote(
      q4,
      createdAt: now.subtract(const Duration(days: 40)),
    );
    await insertItem(q4, p229.id, 900);

    final oldResult = await oldLoad();
    final newResult = await MostOrderedQuery(
      quotes: quotesRepo,
      items: itemsRepo,
    ).load(shelf: shelf);

    // Identical ranking: product, totalQty, order (incl. the tiebreak).
    expect(
      [
        for (final e in newResult) (e.product.id, e.totalQty),
      ],
      [for (final e in oldResult) (e.product.id, e.totalQty)],
    );
    // Guard the guard: the fixture really exercised the filters  the
    // cancelled + old quantities never rank, p229 wins with 24+6=30.
    expect(newResult.first.product.code, '229');
    expect(newResult.first.totalQty, 30);
  });

  test('parity: tied totals keep the first-seen item order in BOTH paths', () async {
    final p229 = shelf.values.firstWhere((p) => p.code == '229');
    final p136 = shelf.values.firstWhere((p) => p.code == '136');
    final now = DateTime.now();
    final q1 = 'q-tie-1';
    await insertQuote(q1, createdAt: now.subtract(const Duration(hours: 2)));
    await insertItem(q1, p229.id, 5);
    await insertItem(q1, p136.id, 5);

    final oldResult = await oldLoad();
    final newResult = await MostOrderedQuery(
      quotes: quotesRepo,
      items: itemsRepo,
    ).load(shelf: shelf);

    expect(
      [for (final e in newResult) e.product.id],
      [for (final e in oldResult) e.product.id],
    );
    expect(newResult.first.product.id, p229.id); // first-seen tiebreak
  });

  test('parity: empty history → both paths return nothing', () async {
    final oldResult = await oldLoad();
    final newResult = await MostOrderedQuery(
      quotes: quotesRepo,
      items: itemsRepo,
    ).load(shelf: shelf);
    expect(oldResult, isEmpty);
    expect(newResult, isEmpty);
  });
}
