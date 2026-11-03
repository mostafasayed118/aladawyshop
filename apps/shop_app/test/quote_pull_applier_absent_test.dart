import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/data/repositories/repositories.dart';

/// S-FIX-17 (shop bug-hunt SYNC wave): the quote pull applier's UPDATE path
/// is absent-safe for totals + status  a legacy page without those keys
/// must not wipe local values with 0/'sent' (the customer/delivery fields'
/// containsKey mirror). PRESENT-but-bad values still degrade exactly as the
/// Q-FIX-22 guard test pins. Additive file  frozen tests untouched.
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

  test(
    'S-FIX-17: an update page without totals/status keys keeps locals',
    () async {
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
            ),
          );

      await applyQuoteRecords(db, supplies, outbox, [
        {
          'server_id': 'srv-twin',
          'server_updated_at': 900,
          // NO status / total_retail / total_wholesale keys (legacy page):
          // nothing local may be wiped.
        },
      ]);

      final q = (await QuoteRepository(
        db: db,
        company: supplies,
      ).byId('srv-twin'))!;
      expect(q.status, 'confirmed');
      expect(q.totalRetail, 5.0);
      expect(q.totalWholesale, 4.0);
      expect(q.serverUpdatedAt, 900);
    },
  );

  test(
    'S-FIX-17: present-but-bad totals still degrade to zero (guard pin)',
    () async {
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
            ),
          );

      await applyQuoteRecords(db, supplies, outbox, [
        {
          'server_id': 'srv-twin',
          'server_updated_at': 900,
          'status': 7, // PRESENT, bad    → existing kept
          'total_retail': {}, // PRESENT, bad → 0
          'total_wholesale': [], // PRESENT, bad → 0
        },
      ]);

      final q = (await QuoteRepository(
        db: db,
        company: supplies,
      ).byId('srv-twin'))!;
      expect(q.status, 'confirmed');
      expect(q.totalRetail, 0.0);
      expect(q.totalWholesale, 0.0);
    },
  );
}
