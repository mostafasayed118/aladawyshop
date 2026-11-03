import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/product_pull_mapper.dart';
import 'package:shop_app/data/repositories/repositories.dart';

/// S-FIX-14/15 (shop bug-hunt SYNC wave): the products pull mapper gets the
/// same type-guard hardening its quote sibling got (Q-FIX-22)  one
/// malformed cell degrades instead of killing the products pull page
/// plus the tombstone fixes: a server RESTORE clears the local tombstone,
/// and the delete branch sits behind the same newer-ts gate as the live
/// path. Additive file  frozen tests untouched.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late ProductRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    repo = ProductRepository(db: db, company: supplies);
  });

  tearDown(() => db.close());

  test(
    'S-FIX-14: a malformed update degrades per-field, the row survives',
    () async {
      final before = (await repo.byCode('229'))!;
      await applyProductRecords(db, supplies, [
        {
          'server_id': 'srv-229',
          'code': '229',
          'name_ar': 42, // not String      → existing kept
          'retail_price': 'free', // not num → existing kept
          'wholesale_price': true, // not num → null (nullable field default)
          'unit': <int>[], // not String    → existing kept
          'best_seller': 'yes', // not bool  → existing kept
          'min_qty': 'lots', // not num     → existing kept
          'server_updated_at': 500,
        },
      ]);

      final after = (await repo.byCode('229'))!;
      expect(
        after.serverUpdatedAt,
        500,
        reason: 'the row itself still applied',
      );
      expect(after.nameAr, before.nameAr);
      expect(after.retailPrice, before.retailPrice);
      expect(after.wholesalePrice, isNull);
      expect(after.unit, before.unit);
      expect(after.bestSeller, before.bestSeller);
      expect(after.minQty, before.minQty);
    },
  );

  test('S-FIX-15: a server-side RESTORE clears the local tombstone', () async {
    await applyProductRecords(db, supplies, [
      {'code': '229', 'deleted_at': 100, 'server_updated_at': 100},
    ]);
    expect((await repo.byCode('229'))!.deletedAt, 100);

    // The server un-deleted the row (live record, newer ts, no deleted_at):
    // the local tombstone must go, not block the revival forever.
    await applyProductRecords(db, supplies, [
      {
        'server_id': 'srv-229',
        'code': '229',
        'retail_price': 44,
        'server_updated_at': 200,
      },
    ]);

    final p = (await repo.byCode('229'))!;
    expect(p.deletedAt, isNull);
    expect(p.retailPrice, 44.0);
    expect(p.serverUpdatedAt, 200);
  });

  test('S-FIX-15: a stale tombstone cannot clobber a newer live row', () async {
    await applyProductRecords(db, supplies, [
      {'code': '229', 'retail_price': 44, 'server_updated_at': 500},
    ]);

    // A late-arriving tombstone stamped OLDER than the local row.
    await applyProductRecords(db, supplies, [
      {'code': '229', 'deleted_at': 100, 'server_updated_at': 100},
    ]);

    final p = (await repo.byCode('229'))!;
    expect(p.deletedAt, isNull);
    expect(p.retailPrice, 44.0);
  });

  test(
    'S-FIX-15: a NEWER tombstone still soft-deletes (gate is not a veto)',
    () async {
      await applyProductRecords(db, supplies, [
        {'code': '229', 'retail_price': 44, 'server_updated_at': 500},
      ]);
      await applyProductRecords(db, supplies, [
        {'code': '229', 'deleted_at': 600, 'server_updated_at': 600},
      ]);
      final p = (await repo.byCode('229'))!;
      expect(p.deletedAt, 600);
    },
  );
}
