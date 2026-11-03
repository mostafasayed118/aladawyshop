import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_csv.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// CATALOG-UX round 10 (B10-5): the pure CSV builder  headers, tier
/// inference, item codes and RFC-4180 escaping, over the real seed.
void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
  });

  tearDown(() => db.close());

  test(
    'round 10: buildQuotesCsv emits headers, tier, items and escaping',
    () async {
      final supplies = CompanyConfig('supplies');
      final products = ProductRepository(db: db, company: supplies);
      final service = QuoteService(
        quotes: QuoteRepository(db: db, company: supplies),
        items: QuoteItemRepository(db: db, company: supplies),
        products: products,
        outbox: OutboxService(db: db, company: supplies),
        company: supplies,
      );
      final p229 = (await products.byCode('229'))!;
      final id = await service.submitQuote(
        lines: [CartLine(product: p229, qty: 24)],
        wholesale: false,
        // The comma + quote cell exercises the RFC-4180 escaping.
        customerName: 'سعيد, "الأمين"',
      );

      final shelf = {for (final p in await products.all()) p.id: p};
      final csv = buildQuotesCsv(
        quotes: await QuoteRepository(db: db, company: supplies).all(),
        items: await QuoteItemRepository(db: db, company: supplies).all(),
        products: shelf,
      );
      final lines = csv.trim().split('\n');

      // Stable English token headers (machine format  see the builder doc).
      expect(
        lines.first,
        'id,date,customer_name,customer_phone,tier,status,items,total',
      );
      // One data row: newest-first single quote.
      expect(lines, hasLength(2));
      expect(lines[1], contains(id));
      // Escaped cell: quoted, inner quotes doubled.
      expect(lines[1], contains('"سعيد, ""الأمين"""'));
      // Tier inference + item code ×qty + total.
      expect(lines[1], contains('retail'));
      expect(lines[1], contains('229 x24'));
      expect(lines[1], contains('960')); // 24 × 40
    },
  );

  test('round 10: empty history renders the header row only', () {
    final csv = buildQuotesCsv(quotes: const [], items: const [], products: {});
    expect(csv.trim().split('\n'), hasLength(1));
    expect(
      csv,
      contains('id,date,customer_name,customer_phone,tier,status,items,total'),
    );
  });

  test(
    'QUOTES-TIER v17: a stored tier decides while totals would infer the opposite',
    () async {
      final supplies = CompanyConfig('supplies');
      // Pull-shaped quote: the stored quote-level tier is 'wholesale', but the
      // totals WOULD infer retail (snapshotSum 10.0 == total_retail, 2.0 off
      // the wholesale figure). The resolver must be STORED-FIRST.
      await applyQuoteRecords(
        db,
        supplies,
        OutboxService(db: db, company: supplies),
        [
          {
            'server_id': 'srv-csv-tier',
            'server_updated_at': 500,
            'tier': 'wholesale',
            'total_retail': 10.0,
            'total_wholesale': 8.0,
            'quote_items': [
              {
                'id': 'srv-it-csv',
                'product_id': 'p-1',
                'qty': 1,
                'price_snapshot': 10.0,
              },
            ],
          },
        ],
      );

      // Prove the premise: the inference alone says retail here.
      expect(
        isWholesaleTier(
          snapshotSum: 10.0,
          totalRetail: 10.0,
          totalWholesale: 8.0,
        ),
        isFalse,
      );

      final csv = buildQuotesCsv(
        quotes: await QuoteRepository(db: db, company: supplies).all(),
        items: await QuoteItemRepository(db: db, company: supplies).all(),
        products: const {},
      );
      final cells = csv.trim().split('\n')[1].split(',');
      expect(cells[4], 'wholesale'); // stored tier wins over the inference
      expect(cells[7], '8.0'); // the wholesale total rides the stored verdict
    },
  );
}
