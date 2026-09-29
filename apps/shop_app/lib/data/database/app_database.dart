import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'shop_tables.dart';

part 'app_database.g.dart';

/// ONE database for shop_app: sync schema (from core) + domain tables on a
/// single connection — quote + outbox commit in one transaction (T9), and
/// PullEngine's cursor advances in the same tx as the domain apply.
///
/// Wiring: `extends _$AppDatabase` (domain codegen) + `implements
/// SyncSchemaDb` (core's narrow sync contract — see its doc for why plain
/// `extends SyncDb` is impossible). The sync table implementations are
/// core's own (`$SyncOutboxTable(this)`), so DDL stays single-sourced.
@DriftDatabase(tables: [Products, Quotes, QuoteItems])
class AppDatabase extends _$AppDatabase implements SyncSchemaDb {
  AppDatabase(super.executor);

  @override
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);

  @override
  late final $SyncMetaTable syncMeta = $SyncMetaTable(this);

  /// v1 = sync tables only (core baseline), v2 adds the three domain tables,
  /// v3 = D1 real-catalog columns (image → image_path rename + description,
  /// min_qty, qty_multiple, is_new, source_url),
  /// v4 = composite pull cursor (`sync_meta.last_pull_id`, core SyncDb v2).
  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createTable(syncOutbox);
          await m.createTable(syncMeta);
          await m.createTable(products);
          await m.createTable(quotes);
          await m.createTable(quoteItems);
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(products);
            await m.createTable(quotes);
            await m.createTable(quoteItems);
          }
          // v2 devices hold the old `image` column; fresh v1→v4 creates the
          // new schema directly. Rename is safe only coming from v2.
          if (from == 2) {
            await customStatement('ALTER TABLE products RENAME COLUMN image TO image_path');
            await m.addColumn(products, products.description);
            await m.addColumn(products, products.minQty);
            await m.addColumn(products, products.qtyMultiple);
            await m.addColumn(products, products.isNew);
            await m.addColumn(products, products.sourceUrl);
          }
          // v3 predates the id tie-breaker on the pull cursor. Without it the
          // engine cannot page past a tied `updated_at` group.
          if (from < 4) {
            await m.addColumn(syncMeta, syncMeta.lastPullId);
          }
        },
      );
}
