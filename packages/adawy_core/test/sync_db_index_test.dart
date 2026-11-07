import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// CORE-DBINDEX: the drift migrator's `createTable` does NOT create
/// @TableIndex-declared indexes (verified in drift 2.35.1 migration.dart —
/// only `createAll` walks indexes, an explicit `createTable` does not) —
/// `onCreate` must issue explicit `createIndex` calls or every fresh install
/// silently lacks the outbox push index (full scans on every tenant outbox
/// query). This pins that a FRESH database actually carries every declared
/// index in sqlite_master, and that the generated `Index` instance is
/// reachable through the public barrel (the import path consumers need to
/// reference it in their own migrations).
///
/// The second test pins the v3 backfill: a v2-state file db (the shape every
/// pre-fix install has  v2 `onCreate` created both tables bare) must end up
/// with the index after the onUpgrade arm runs.
void main() {
  test('fresh install creates every @TableIndex declared in core', () async {
    final db = SyncDb(NativeDatabase.memory());
    addTearDown(db.close);

    // Public-barrel import path for consumers: after
    // `import 'package:adawy_core/adawy_core.dart'`, the generated
    // `_$SyncDb.syncOutboxPushIdx` instance rides on every SyncDb.
    expect(db.syncOutboxPushIdx.entityName, 'sync_outbox_push_idx');

    // CORE-ALIGNMENT: the STANDALONE instance is the shared DDL source for
    // app databases implementing SyncSchemaDb on their own generated class
    // (shop's AppDatabase)  reachable from the barrel, same index name,
    // and idempotent SQL (IF NOT EXISTS) so both creation paths coexist.
    expect(syncOutboxPushIdx.entityName, 'sync_outbox_push_idx');
    expect(
      syncOutboxPushIdx.createStatementsByDialect.values,
      everyElement(contains('IF NOT EXISTS')),
    );

    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final names = rows.map((r) => r.data['name'] as String).toSet();

    expect(
      names,
      containsAll(<String>['sync_outbox_push_idx', 'sync_outbox_entity_idx']),
    );

    // PERF (audit 2026-11-06): the entity index is the standalone DDL source
    // app databases import; same idempotent contract as the push index.
    expect(syncOutboxEntityIdx.entityName, 'sync_outbox_entity_idx');
    expect(
      syncOutboxEntityIdx.createStatementsByDialect.values,
      everyElement(contains('IF NOT EXISTS')),
    );
  });

  test('v2 device upgrading to v3 gets the index backfilled', () async {
    final dir = Directory.systemTemp.createTempSync('core_dbindex');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = dir.uri.resolve('v2.db').toFilePath();

    // Simulate a pre-fix v2 device on a db created by CURRENT code:
    // the v2 strategy (bare createTable, no index) at user_version 2.
    // Restart tests need a FILE db  memory dies with the connection.
    final v2 = _V2SyncDb(NativeDatabase(File(path)));
    await v2.customSelect('SELECT 1').getSingle();
    await v2.close();

    final db = SyncDb(NativeDatabase(File(path)));
    addTearDown(db.close);

    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final names = rows.map((r) => r.data['name'] as String).toSet();
    expect(names, contains('sync_outbox_push_idx'));

    // The version must have advanced  else the next open re-runs the
    // upgrade and the second CREATE INDEX crashes on the existing index.
    final versionRow = await db
        .customSelect('SELECT * FROM pragma_user_version')
        .getSingle();
    expect(versionRow.data['user_version'], 4);
  });

  test(
    'v3 device upgrading to v4 gains the entity index (idempotent SQL)',
    () async {
      final dir = Directory.systemTemp.createTempSync('core_dbindex_v3');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = dir.uri.resolve('v3.db').toFilePath();

      // A real v3 device: both tables + the push index, user_version 3.
      final v3 = _V3SyncDb(NativeDatabase(File(path)));
      await v3.customSelect('SELECT 1').getSingle();
      await v3.close();

      final db = SyncDb(NativeDatabase(File(path)));
      addTearDown(db.close);

      final names =
          (await db
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type = 'index'",
                  )
                  .get())
              .map((r) => r.data['name'] as String)
              .toSet();
      expect(
        names,
        containsAll(<String>['sync_outbox_push_idx', 'sync_outbox_entity_idx']),
      );

      final versionRow = await db
          .customSelect('SELECT * FROM pragma_user_version')
          .getSingle();
      expect(versionRow.data['user_version'], 4);

      // Re-opening must NOT throw on the already-present entity index (its SQL
      // is IF NOT EXISTS  that is the whole point of the standalone instance).
      await db.close();
      final reopened = SyncDb(NativeDatabase(File(path)));
      addTearDown(reopened.close);
      final again =
          (await reopened
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type = 'index'",
                  )
                  .get())
              .map((r) => r.data['name'] as String)
              .toSet();
      expect(again, contains('sync_outbox_entity_idx'));
    },
  );
}

/// The pre-CORE-DBINDEX strategy: v2 tables created bare (no index),
/// exactly what every install before the fix carries on disk.
class _V2SyncDb extends SyncDb {
  _V2SyncDb(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(syncOutbox);
      await m.createTable(syncMeta);
    },
  );
}

/// A real v3 device: tables + the push index only (the shape every install
/// carried between CORE-DBINDEX and the 2026-11-06 entity index).
class _V3SyncDb extends SyncDb {
  _V3SyncDb(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(syncOutbox);
      await m.createTable(syncMeta);
      await m.createIndex(syncOutboxPushIdx);
    },
  );
}
