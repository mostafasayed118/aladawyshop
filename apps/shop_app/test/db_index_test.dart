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
}
