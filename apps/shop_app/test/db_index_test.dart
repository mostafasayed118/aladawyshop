import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';

/// SHOP-DBINDEX: the drift migrator's `createTable` does NOT create
/// @TableIndex-declared indexes (verified in drift migration.dart, GROUP-
/// HARDEN G2) — onCreate must issue explicit `createIndex` calls or every
/// fresh install silently lacks ALL of them (full scans on every shelf/
/// history/tenant query). This pins that a FRESH database actually carries
/// every declared index in sqlite_master.
/// SHOP-DIP-2: the set also covers core's sync_outbox_push_idx (declared on
/// SyncOutbox in core's sync_db.dart; created here explicitly — see
/// AppDatabase.onCreate).
void main() {
  test('fresh install creates every @TableIndex declared in shop_tables + core sync', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final names = rows.map((r) => r.data['name'] as String).toSet();

    expect(names, containsAll(<String>[
      'sync_outbox_push_idx',
      'products_company_idx',
      'quotes_company_idx',
      'quote_items_company_quote_idx',
    ]));
  });

  test('v10 -> v11 upgrade backfills all 4 indexes on an existing install; data survives', () async {
    // SHOP-DBINDEX-2 (the PM gap): every install predating SHOP-DBINDEX has
    // a db ALREADY >= v2 — its upgrade path never hits the `from < 2` arm,
    // so it reached v10 with NONE of the 4 indexes. Simulate such a device:
    // all 7 tables at the current shape, ZERO indexes, user_version = 10.
    // (A real v10 db is table-identical to v11 — the version carries no DDL.)
    final tempDir = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'db_index_test_${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    addTearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows AV race — cleanup ≠ assert (same pattern as cart_draft_test).
      }
    });
    final dbPath = '${tempDir.path}${Platform.pathSeparator}backfill.db';

    // ── session 1: create at the current version, seed rows, strip indexes,
    // rewind the version marker to 10 ──
    final db1 = AppDatabase(NativeDatabase(File(dbPath)));
    await db1.into(db1.products).insert(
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
    await db1.into(db1.quotes).insert(
          QuotesCompanion.insert(id: 'q1', companyId: 'supplies', createdAt: 1000),
        );
    await db1.into(db1.quoteItems).insert(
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
      expect(preNames, isNot(contains(name)), reason: 'simulated v10 must lack $name');
    }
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

    // The upgrade touched indexes only — every seeded row survived.
    final product = await db2.select(db2.products).getSingle();
    expect(product.code, '229');
    final quote = await db2.select(db2.quotes).getSingle();
    expect(quote.id, 'q1');
    final item = await db2.select(db2.quoteItems).getSingle();
    expect(item.quoteId, 'q1');
    expect(item.productId, 'p1');
  });
}
