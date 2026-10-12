import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/data/repositories/repositories.dart';

/// E4-PERLINE (2026-10-12): the server page's per-line `tier` lands in the
/// local `quote_items.tier` snapshot. Only the two canonical strings apply;
/// absent key / JSON-null / malformed values degrade to null (unstamped) 
/// the same Q-FIX-22 guard shape the note mapping pins. Additive file 
/// frozen tests untouched.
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

  test('pulled item tiers retail/wholesale map into quote_items.tier', () async {
    await applyQuoteRecords(db, supplies, outbox, [
      {
        'server_id': 'srv-tier-1',
        'server_updated_at': 500,
        'quote_items': [
          {
            'id': 'srv-it-r',
            'product_id': 'prod-unknown-r', // no local twin  raw passthrough
            'qty': 1,
            'price_snapshot': 10.0,
            'tier': 'retail',
          },
          {
            'id': 'srv-it-w',
            'product_id': 'prod-unknown-w',
            'qty': 2,
            'price_snapshot': 8.0,
            'tier': 'wholesale',
          },
        ],
      },
    ]);

    final items = await QuoteItemRepository(
      db: db,
      company: supplies,
    ).byQuote('srv-tier-1');
    expect(items, hasLength(2));
    expect(items.firstWhere((i) => i.id == 'srv-it-r').tier, 'retail');
    expect(items.firstWhere((i) => i.id == 'srv-it-w').tier, 'wholesale');
  });

  test('absent + malformed tiers degrade to null (unstamped)', () async {
    await applyQuoteRecords(db, supplies, outbox, [
      {
        'server_id': 'srv-tier-2',
        'server_updated_at': 500,
        'quote_items': [
          {
            // ABSENT tier key: a legacy pre-per-line server page.
            'id': 'srv-it-absent',
            'product_id': 'p-absent',
            'qty': 1,
            'price_snapshot': 5.0,
          },
          {
            'id': 'srv-it-null',
            'product_id': 'p-null',
            'qty': 1,
            'price_snapshot': 5.0,
            'tier': null, // JSON null -> null
          },
          {
            'id': 'srv-it-num',
            'product_id': 'p-num',
            'qty': 1,
            'price_snapshot': 5.0,
            'tier': 7, // not a String -> null
          },
          {
            'id': 'srv-it-garbage',
            'product_id': 'p-garbage',
            'qty': 1,
            'price_snapshot': 5.0,
            'tier': 'premium', // off-value String -> null
          },
        ],
      },
    ]);

    final items = await QuoteItemRepository(
      db: db,
      company: supplies,
    ).byQuote('srv-tier-2');
    expect(items, hasLength(4));
    expect(items.firstWhere((i) => i.id == 'srv-it-absent').tier, isNull);
    expect(items.firstWhere((i) => i.id == 'srv-it-null').tier, isNull);
    expect(items.firstWhere((i) => i.id == 'srv-it-num').tier, isNull);
    expect(items.firstWhere((i) => i.id == 'srv-it-garbage').tier, isNull);
  });
}
