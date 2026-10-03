import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/most_ordered.dart';

/// CATALOG-UX round 11 (B11-4): the pure most-ordered aggregation —
/// cancelled quotes EXCLUDED and the window clamped to the last 30 days,
/// ranking descending, dead shelf rows dropped.
void main() {
  late AppDatabase db;
  late ProductRepository products;
  late List<Product> shelf;
  final supplies = CompanyConfig('supplies');

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, supplies);
    products = ProductRepository(db: db, company: supplies);
    shelf = await products.all();
  });

  tearDown(() => db.close());

  test('cancelled quotes and >30-day-old quotes do not count', () async {
    final now = DateTime(2026, 10, 3, 12);
    final fresh = now.millisecondsSinceEpoch;
    final old = now.subtract(const Duration(days: 40)).millisecondsSinceEpoch;
    final p229 = (await products.byCode('229'))!;
    final p136 = (await products.byCode('136'))!;
    final quotes = [
      // Fresh active: 229 x5.
      Quote(
        id: 'q1',
        companyId: 'supplies',
        status: 'sent',
        totalRetail: 0,
        totalWholesale: 0,
        createdAt: fresh,
      ),
      // Fresh CANCELLED: would carry 229 x100 — must not count.
      Quote(
        id: 'q2',
        companyId: 'supplies',
        status: 'cancelled',
        totalRetail: 0,
        totalWholesale: 0,
        createdAt: fresh,
      ),
      // OLD active: would carry 229 x50 — outside the 30-day window.
      Quote(
        id: 'q3',
        companyId: 'supplies',
        status: 'sent',
        totalRetail: 0,
        totalWholesale: 0,
        createdAt: old,
      ),
    ];
    final items = [
      QuoteItem(
        id: 'i1',
        companyId: 'supplies',
        quoteId: 'q1',
        productId: p229.id,
        qty: 5,
        priceSnapshot: 40,
      ),
      QuoteItem(
        id: 'i2',
        companyId: 'supplies',
        quoteId: 'q2',
        productId: p229.id,
        qty: 100,
        priceSnapshot: 40,
      ),
      QuoteItem(
        id: 'i3',
        companyId: 'supplies',
        quoteId: 'q3',
        productId: p229.id,
        qty: 50,
        priceSnapshot: 40,
      ),
      QuoteItem(
        id: 'i4',
        companyId: 'supplies',
        quoteId: 'q1',
        productId: p136.id,
        qty: 2,
        priceSnapshot: 10,
      ),
    ];
    final shelfMap = {for (final p in shelf) p.id: p};
    final entries = mostOrderedProducts(
      quotes: quotes,
      items: items,
      shelf: shelfMap,
      now: now,
    );
    // Only q1 survives the filter: 229 x5 ranks above 136 x2.
    expect(entries, hasLength(2));
    expect(entries[0].product.code, p229.code);
    expect(entries[0].totalQty, 5);
    expect(entries[1].product.code, p136.code);
    expect(entries[1].totalQty, 2);
  });
}
