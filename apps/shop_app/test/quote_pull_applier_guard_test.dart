import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/data/repositories/repositories.dart';

/// Q-FIX-22: server-sourced values go through type guards, not hard casts 
/// ONE malformed cell must degrade to the field default, never kill the
/// whole pull page (a cast throw inside apply fails the page WITHOUT
/// advancing the cursor  the whole pull dies on replay). Well-formed
/// fields keep byte-identical values (the frozen quotes_pull_test pins
/// those); THIS file pins the malformed shapes on all three surfaces:
/// the update path, _insertServerQuote, and _replaceItems.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late OutboxService outbox;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    outbox = OutboxService(db: db, company: supplies);
  });

  tearDown(() => db.close());

  test('malformed FRESH quote applies with field defaults (no throw)', () async {
    await applyQuoteRecords(db, supplies, outbox, [
      {
        'server_id': 'srv-bad-1',
        'server_updated_at': 500,
        'status': 42, // not a String        → default 'sent'
        'total_retail': 'NaN-ish', // not num → 0
        'total_wholesale': true, // not num   → 0
        'created_at': 'not-a-ts', // not num  → now (just assert sane)
        'customer_name': 7, // not String     → null
        'customer_phone': <int>[], // not String → null
        'delivery_address': 1.5, // not String → null
        'delivery_slot': false, // not String  → null
        'quote_items': [
          {
            'product_id': 'srv-prod-unknown', // no local twin  raw passthrough
            'qty': 'lots', // not num            → 1
            'price_snapshot': 'free', // not num  → 0
            'note': 99, // not String            → null
          },
        ],
      },
    ]);

    final repo = QuoteRepository(db: db, company: supplies);
    final q = (await repo.byId('srv-bad-1'))!;
    expect(q.status, 'sent');
    expect(q.totalRetail, 0.0);
    expect(q.totalWholesale, 0.0);
    // The String-typed created_at fell back to "now"  sane epoch, not a crash.
    expect(q.createdAt, greaterThan(0));
    expect(q.customerName, isNull);
    expect(q.customerPhone, isNull);
    expect(q.deliveryAddress, isNull);
    expect(q.deliverySlot, isNull);

    final items = await QuoteItemRepository(
      db: db,
      company: supplies,
    ).byQuote('srv-bad-1');
    expect(items, hasLength(1));
    expect(items.single.productId, 'srv-prod-unknown');
    expect(items.single.qty, 1);
    expect(items.single.priceSnapshot, 0.0);
    expect(items.single.note, isNull);
  });

  test('malformed UPDATE keeps existing status, zeroes bad totals', () async {
    // Local twin the page updates (newer server ts, not owned by the outbox).
    await db
        .into(db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: 'srv-twin',
            companyId: supplies.companyId,
            status: const Value('confirmed'),
            totalRetail: const Value(5),
            totalWholesale: const Value(4),
            createdAt: 0,
            customerName: const Value('المحل'),
          ),
        );
    await db
        .into(db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: 'srv-twin-2',
            companyId: supplies.companyId,
            status: const Value('sent'),
            createdAt: 0,
          ),
        );
    await applyQuoteRecords(db, supplies, outbox, [
      {
        'server_id': 'srv-twin',
        'server_updated_at': 900,
        'status': 7, // not String    → keeps existing 'confirmed'
        'total_retail': {}, // not num → 0
        'total_wholesale': [], // not num → 0
        'deleted_at': 'soon', // not num  → null (not soft-deleted)
        'customer_name': 3, // PRESENT key, wrong type → degrades to null
      },
      {
        'server_id': 'srv-twin-2',
        'server_updated_at': 901,
        // Well-formed sibling on the SAME page still lands intact  the
        // malformed row cannot poison its page.
        'status': 'ordered',
        'total_retail': 12,
        'total_wholesale': 10,
      },
    ]);

    final repo = QuoteRepository(db: db, company: supplies);
    final q = (await repo.byId('srv-twin'))!;
    expect(q.status, 'confirmed'); // malformed status → existing kept
    expect(q.totalRetail, 0.0);
    expect(q.totalWholesale, 0.0);
    expect(q.deletedAt, isNull);
    expect(q.customerName, isNull);
    expect(q.serverUpdatedAt, 900);

    final q2 = (await repo.byId('srv-twin-2'))!;
    expect(q2.status, 'ordered');
    expect(q2.totalRetail, 12.0);
    expect(q2.totalWholesale, 10.0);
    expect(q2.serverUpdatedAt, 901);
  });
}
