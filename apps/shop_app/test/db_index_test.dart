import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';

/// SHOP-DBINDEX: the drift migrator's `createTable` does NOT create
/// @TableIndex-declared indexes (verified in drift migration.dart, GROUP-
/// HARDEN G2)  onCreate must issue explicit `createIndex` calls or every
/// fresh install silently lacks ALL of them (full scans on every shelf/
/// history/tenant query). This pins that a FRESH database actually carries
/// every declared index in sqlite_master.
/// SHOP-DIP-2: the set also covers core's sync_outbox_push_idx (declared on
/// SyncOutbox in core's sync_db.dart; created here explicitly  see
/// AppDatabase.onCreate).
void main() {
  test(
    'fresh install creates every @TableIndex declared in shop_tables + core sync',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final rows = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      final names = rows.map((r) => r.data['name'] as String).toSet();

      expect(
        names,
        containsAll(<String>[
          'sync_outbox_push_idx',
          // PERF (audit 2026-11-06, v18): the entity-scoped outbox index.
          'sync_outbox_entity_idx',
          'products_company_idx',
          'quotes_company_idx',
          'quote_items_company_quote_idx',
        ]),
      );
    },
  );

  test(
    'v17 -> v18 upgrade adds sync_outbox_entity_idx (IF NOT EXISTS safe)',
    () async {
      final tempDir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'sync_entity_idx_${DateTime.now().microsecondsSinceEpoch}',
      )..createSync(recursive: true);
      addTearDown(() {
        try {
          tempDir.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows AV race  cleanup ≠ assert (same pattern as above).
        }
      });
      final dbPath = '${tempDir.path}${Platform.pathSeparator}entity.db';

      // A real v17 device: current tables, the push index only, marker rewound.
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      await db1.customStatement('DROP INDEX sync_outbox_entity_idx');
      await db1.customStatement('PRAGMA user_version = 17');
      final pre = await db1
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      expect(
        pre.map((r) => r.data['name'] as String).toSet(),
        isNot(contains('sync_outbox_entity_idx')),
        reason: 'simulated v17 must lack the entity index',
      );
      await db1.close(); // Windows file lock: close before reopen

      final db2 = AppDatabase(NativeDatabase(File(dbPath)));
      addTearDown(db2.close);
      final names =
          (await db2
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type = 'index'",
                  )
                  .get())
              .map((r) => r.data['name'] as String)
              .toSet();
      expect(names, contains('sync_outbox_entity_idx'));

      // The arm is re-runnable: IF NOT EXISTS means a second upgrade pass (or a
      // device that already created it in onCreate) can never crash.
      await db2.customStatement(
        'CREATE INDEX IF NOT EXISTS sync_outbox_entity_idx '
        'ON sync_outbox (company_id, entity_type, entity_id)',
      );
      final versionRow = await db2
          .customSelect('SELECT * FROM pragma_user_version')
          .getSingle();
      expect(versionRow.data['user_version'], 18);
    },
  );

  test(
    'v10 -> v11 upgrade backfills all 4 indexes on an existing install; data survives',
    () async {
      // SHOP-DBINDEX-2 (the PM gap): every install predating SHOP-DBINDEX has
      // a db ALREADY >= v2  its upgrade path never hits the `from < 2` arm,
      // so it reached v10 with NONE of the 4 indexes. Simulate such a device:
      // all 7 tables at the current shape, ZERO indexes, user_version = 10.
      // (A real v10 db is table-identical to v11  the version carries no DDL.)
      final tempDir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'db_index_test_${DateTime.now().microsecondsSinceEpoch}',
      )..createSync(recursive: true);
      addTearDown(() {
        try {
          tempDir.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows AV race  cleanup ≠ assert (same pattern as cart_draft_test).
        }
      });
      final dbPath = '${tempDir.path}${Platform.pathSeparator}backfill.db';

      // ── session 1: create at the current version, seed rows, strip indexes,
      // rewind the version marker to 10 ──
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      await db1
          .into(db1.products)
          .insert(
            ProductsCompanion.insert(
              id: 'p1',
              companyId: 'supplies',
              code: '229',
              nameAr: 'شاي',
              nameEn: 'Tea',
              category: 'beverages',
              retailPrice: 30,
              unit: 'علبة',
            ),
          );
      await db1
          .into(db1.quotes)
          .insert(
            QuotesCompanion.insert(
              id: 'q1',
              companyId: 'supplies',
              createdAt: 1000,
            ),
          );
      await db1
          .into(db1.quoteItems)
          .insert(
            QuoteItemsCompanion.insert(
              id: 'qi1',
              companyId: 'supplies',
              quoteId: 'q1',
              productId: 'p1',
              priceSnapshot: 30,
            ),
          );

      const droppedIndexes = [
        'sync_outbox_push_idx',
        'products_company_idx',
        'quotes_company_idx',
        'quote_items_company_quote_idx',
      ];
      for (final name in droppedIndexes) {
        await db1.customStatement('DROP INDEX $name');
      }
      // Sanity on the SAME connection (a probe reopen here would itself run
      // the 10 -> 11 migration and re-create everything it backfills).
      final pre = await db1
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      final preNames = pre.map((r) => r.data['name'] as String).toSet();
      for (final name in droppedIndexes) {
        expect(
          preNames,
          isNot(contains(name)),
          reason: 'simulated v10 must lack $name',
        );
      }
      // TINT-CODE (v12): category_code joins the rewind  every addColumn
      // migration's column must be DROPPED during the simulate-old step, else
      // the guarded add hits duplicate-column and the upgrade dies (house
      // rule, CATALOG-UX round 10).
      await db1.customStatement(
        'ALTER TABLE products DROP COLUMN category_code',
      );
      // W3-DATA (v15): options_json joins the rewind (same rule).
      await db1.customStatement(
        'ALTER TABLE products DROP COLUMN options_json',
      );
      // E4-PERLINE (v16): both tier columns join the rewind (same rule  a
      // v10 device predates per-line tier entirely).
      await db1.customStatement('ALTER TABLE cart_draft DROP COLUMN tier');
      await db1.customStatement('ALTER TABLE quote_items DROP COLUMN tier');
      // QUOTES-TIER (v17): the quote-level tier joins the rewind (same rule
      //  a v10 device predates the quote-level tier too).
      await db1.customStatement('ALTER TABLE quotes DROP COLUMN tier');
      // NOTIF N-DATA (v14): the notifications cache table joins the rewind
      // (same duplicate-table guard rule as every createTable migration).
      await db1.customStatement('DROP TABLE notifications');
      await db1.customStatement('PRAGMA user_version = 10');
      await db1.close(); // Windows file lock: close before reopen

      // ── session 2: reopen under current code → true 10 -> 11 onUpgrade ──
      final db2 = AppDatabase(NativeDatabase(File(dbPath)));
      addTearDown(db2.close);

      final rows = await db2
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      final names = rows.map((r) => r.data['name'] as String).toSet();
      expect(names, containsAll(droppedIndexes));

      // The upgrade touched indexes only  every seeded row survived.
      final product = await db2.select(db2.products).getSingle();
      expect(product.code, '229');
      final quote = await db2.select(db2.quotes).getSingle();
      expect(quote.id, 'q1');
      final item = await db2.select(db2.quoteItems).getSingle();
      expect(item.quoteId, 'q1');
      expect(item.productId, 'p1');
    },
  );

  test(
    'v11 -> v12 upgrade backfills category_code for the 6 seeded families; unknown stays NULL',
    () async {
      // TINT-CODE: simulate a REAL v11 device (schema identical to current
      // minus category_code, marker rewound)  the reopen performs a true
      // v11 -> v12 onUpgrade whose arm addColumn()s + CASE-backfills from the
      // single productCategoryCodeByName map. Also proves the fresh-install
      // mechanism first: seedSupplies inserts the codes directly (ONE
      // mechanism  no post-seed backfill pass).
      final tempDir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'db_index_test_${DateTime.now().microsecondsSinceEpoch}',
      )..createSync(recursive: true);
      addTearDown(() {
        try {
          tempDir.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows AV race  cleanup ≠ assert (same pattern as cart_draft_test).
        }
      });
      final dbPath = '${tempDir.path}${Platform.pathSeparator}tint_code.db';

      // ── session 1: create at the current version, seed, add an
      // unknown-category row, strip the column, rewind to 11 ──
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      final company = CompanyConfig('supplies');
      await seedSupplies(db1, company);
      // Fresh-install mechanism proof: every seeded row is born coded.
      final seeded = await db1.select(db1.products).get();
      expect(seeded, hasLength(demoSeedProductCount));
      expect(seeded.map((p) => p.categoryCode), everyElement(isNotNull));
      // A product whose category is NOT one of the six families.
      await db1
          .into(db1.products)
          .insert(
            ProductsCompanion.insert(
              id: 'p-unknown',
              companyId: company.companyId,
              code: '999',
              nameAr: 'مجهول',
              nameEn: 'Unknown',
              category: 'غير مصنف',
              retailPrice: 10,
              unit: 'قطعة',
            ),
          );

      await db1.customStatement(
        'ALTER TABLE products DROP COLUMN category_code',
      );
      // W3-DATA (v15): options_json joins the rewind (same rule).
      await db1.customStatement(
        'ALTER TABLE products DROP COLUMN options_json',
      );
      // E4-PERLINE (v16): both tier columns join the rewind (same rule  a
      // v11 device predates per-line tier entirely).
      await db1.customStatement('ALTER TABLE cart_draft DROP COLUMN tier');
      await db1.customStatement('ALTER TABLE quote_items DROP COLUMN tier');
      // QUOTES-TIER (v17): the quote-level tier joins the rewind (same rule
      //  a v11 device predates the quote-level tier too).
      await db1.customStatement('ALTER TABLE quotes DROP COLUMN tier');
      // NOTIF N-DATA (v14): the notifications cache table joins the rewind
      // (same duplicate-table guard rule as every createTable migration).
      await db1.customStatement('DROP TABLE notifications');
      await db1.customStatement('PRAGMA user_version = 11');
      await db1.close(); // Windows file lock: close before reopen

      // ── session 2: reopen under current code → true 11 -> 12 onUpgrade ──
      final db2 = AppDatabase(NativeDatabase(File(dbPath)));
      addTearDown(db2.close);

      final rows = await db2.select(db2.products).get();
      // All 6 seeded families carry their stable code after the backfill.
      for (final entry in productCategoryCodeByName.entries) {
        expect(
          rows.where((p) => p.category == entry.key).map((p) => p.categoryCode),
          everyElement(entry.value),
          reason: '${entry.key} must backfill to ${entry.value}',
        );
      }
      // Unknown names never invent codes  NULL, exactly as before.
      final unknown = rows.singleWhere((p) => p.category == 'غير مصنف');
      expect(unknown.categoryCode, isNull);
    },
  );
}
