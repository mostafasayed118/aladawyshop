import 'package:drift/drift.dart';

import 'sync_schema.dart';

part 'sync_db.g.dart';

/// Local operation kind  stored as text (`create` | `update` | `delete`).
enum SyncOperation { create, update, delete }

/// Outbox row lifecycle  stored as text.
/// `pending` → `syncing` → `acked`, or `syncing` → `pending`/`failed`.
enum OutboxStatus { pending, syncing, failed, acked }

/// Offline-first outbox (sync-design.md §2): one row per local write,
/// created in the SAME transaction as the write itself. The push engine
/// (a later task) drains it; this file owns storage only  no networking.
@TableIndex(
  name: 'sync_outbox_push_idx',
  columns: {#companyId, #status, #createdAt},
)
// PERF (2026-11-06 audit, top-5 #5): the entity-scoped probes
// (`hasPendingOutbox`, `_pendingOutboxEntityIds`, `resolveQuoteSyncState*`)
// filter `(company_id, entity_type, entity_id)` with STATUS as a predicate
// only — the push index above cannot serve them, so every quote row paid a
// scan. Single DDL source for app DBs: core's standalone
// `syncOutboxEntityIdx` (sync_schema.dart), same name + IF NOT EXISTS.
@TableIndex(
  name: 'sync_outbox_entity_idx',
  columns: {#companyId, #entityType, #entityId},
)
class SyncOutbox extends Table {
  /// Local uuid v4.
  TextColumn get id => text()();

  /// Tenant owner  every query filters on it (multitenancy.md §5).
  TextColumn get companyId => text()();

  /// E.g. quote, qc_check, order_note.
  TextColumn get entityType => text()();

  /// Id of the local record.
  TextColumn get entityId => text()();

  TextColumn get operation => textEnum<SyncOperation>()();

  /// Snapshot of the record at write time.
  TextColumn get payloadJson => text()();

  /// uuid v4, generated once at enqueue, never changes  server dedupes on it.
  TextColumn get idempotencyKey => text().unique()();

  TextColumn get status => textEnum<OutboxStatus>()();

  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  TextColumn get lastError => text().nullable()();

  /// Epoch ms.
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Pull cursors (sync-design.md §5): `scope` e.g. `quotes:supplies`.
/// Lives in Drift next to the data  never in shared_preferences.
///
/// [lastPullId] is the SECOND half of the cursor. `lastPullAt` alone is not a
/// unique sort key in practice: every row seeded or bulk-updated in one
/// statement shares an `updated_at`, so an exclusive `updated_at > cursor`
/// window skips the whole tied group on the next page. Pairing the timestamp
/// with the row id makes the cursor total, which is what lets the server page
/// without silently dropping rows.
class SyncMeta extends Table {
  TextColumn get scope => text()();
  IntColumn get lastPullAt => integer()();

  /// Tie-breaker half of the composite cursor (server row id). Empty string
  /// means "no id yet"  it sorts before every uuid text, so a fresh cursor
  /// still matches from the very beginning.
  TextColumn get lastPullId => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {scope};
}

@DriftDatabase(tables: [SyncOutbox, SyncMeta])
class SyncDb extends _$SyncDb implements SyncSchemaDb {
  SyncDb(super.executor);

  /// v2 adds `sync_meta.last_pull_id` (composite pull cursor).
  /// v3 creates `sync_outbox_push_idx` explicitly (CORE-DBINDEX)  the
  /// migrator's `createTable` does NOT create @TableIndex indexes (drift
  /// 2.35.1), so every db created through the v2 strategy lacked it; the
  /// upgrade arm backfills it on existing v2 devices (core convention:
  /// every schema change = version bump + documented arm, as in v2).
  /// v4 adds `sync_outbox_entity_idx` (audit 2026-11-06): the entity-scoped
  /// outbox probes had no covering index.
  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(syncOutbox);
      await m.createTable(syncMeta);
      // CORE-DBINDEX: the migrator's createTable does NOT create
      // @TableIndex-declared indexes (verified in drift 2.35.1
      // migration.dart)  fresh installs silently lacked the outbox push
      // index (full scans on every tenant outbox query).
      await m.createIndex(syncOutboxPushIdx);
      await m.createIndex(syncOutboxEntityIdx);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(syncMeta, syncMeta.lastPullId);
      }
      // CORE-DBINDEX: v2 devices were created without the index (the
      // createTable gap above)  backfill on the way to v3. Plain
      // CREATE INDEX is safe: no v2 db can already have it.
      if (from < 3) {
        await m.createIndex(syncOutboxPushIdx);
      }
      // v4 (audit 2026-11-06): the entity index carries IF NOT EXISTS in its
      // SQL, so this arm is idempotent on dbs that already have it.
      if (from < 4) {
        await m.createIndex(syncOutboxEntityIdx);
      }
    },
  );
}
