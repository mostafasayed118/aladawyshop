import 'package:drift/drift.dart';

import 'sync_schema.dart';

part 'sync_db.g.dart';

/// Local operation kind — stored as text (`create` | `update` | `delete`).
enum SyncOperation { create, update, delete }

/// Outbox row lifecycle — stored as text.
/// `pending` → `syncing` → `acked`, or `syncing` → `pending`/`failed`.
enum OutboxStatus { pending, syncing, failed, acked }

/// Offline-first outbox (sync-design.md §2): one row per local write,
/// created in the SAME transaction as the write itself. The push engine
/// (a later task) drains it; this file owns storage only — no networking.
@TableIndex(name: 'sync_outbox_push_idx', columns: {#companyId, #status, #createdAt})
class SyncOutbox extends Table {
  /// Local uuid v4.
  TextColumn get id => text()();

  /// Tenant owner — every query filters on it (multitenancy.md §5).
  TextColumn get companyId => text()();

  /// E.g. quote, qc_check, order_note.
  TextColumn get entityType => text()();

  /// Id of the local record.
  TextColumn get entityId => text()();

  TextColumn get operation => textEnum<SyncOperation>()();

  /// Snapshot of the record at write time.
  TextColumn get payloadJson => text()();

  /// uuid v4, generated once at enqueue, never changes — server dedupes on it.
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
/// Lives in Drift next to the data — never in shared_preferences.
class SyncMeta extends Table {
  TextColumn get scope => text()();
  IntColumn get lastPullAt => integer()();

  @override
  Set<Column> get primaryKey => {scope};
}

@DriftDatabase(tables: [SyncOutbox, SyncMeta])
class SyncDb extends _$SyncDb implements SyncSchemaDb {
  SyncDb(super.executor);

  @override
  int get schemaVersion => 1;
}
