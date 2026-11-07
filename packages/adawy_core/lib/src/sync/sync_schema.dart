import 'package:drift/drift.dart';

import 'sync_db.dart';

/// CORE-DBINDEX alignment: the one importable definition of the outbox push
/// index. Drift's codegen binds @TableIndex instances late-final to the
/// generated db class (sync_db.g.dart)  app databases that implement
/// [SyncSchemaDb] on their own generated class (shop_app's AppDatabase) can
/// never see it, which forced a hand-written duplicate there. This
/// standalone instance is the single DDL source for both: the SQL carries
/// SQLite's native `IF NOT EXISTS` so re-running it on a db that created the
/// index through either path is safe (drift executes the stored statement
/// verbatim  drift 2.35.1 injects no IF NOT EXISTS of its own).
final Index syncOutboxPushIdx = Index(
  'sync_outbox_push_idx',
  'CREATE INDEX IF NOT EXISTS sync_outbox_push_idx '
      'ON sync_outbox (company_id, status, created_at)',
);

/// PERF (audit 2026-11-06): the ENTITY-scoped outbox probes
/// (`OutboxService.hasPendingOutbox`, `QuotePullApplier._pendingOutboxEntityIds`,
/// `resolveQuoteSyncState(s)`) filter `(company_id, entity_type, entity_id)`.
/// The push index above leads with `status`, so it cannot serve them
/// without this one every quote row pays a scan. Same single-source contract
/// as the push index: SQL carries `IF NOT EXISTS`, so the core v4 arm, shop's
/// AppDatabase v18 arm and any future implementor can all issue it safely.
final Index syncOutboxEntityIdx = Index(
  'sync_outbox_entity_idx',
  'CREATE INDEX IF NOT EXISTS sync_outbox_entity_idx '
      'ON sync_outbox (company_id, entity_type, entity_id)',
);

/// Narrow contract over the sync tables + the query surface the sync stack
/// needs  nothing else.
///
/// Why this exists (T7): app databases (e.g. shop_app's `AppDatabase`) must
/// UNION the sync schema with their domain tables on ONE connection (quote +
/// outbox in one transaction, pull cursor in the same tx as the apply).
/// Drift's generator emits `abstract class _$X` (not a mixin), so an app
/// database cannot extend both its generated class and [SyncDb]  it
/// `implements` this interface instead, binding core's table
/// implementations (`$SyncOutboxTable(this)`) to itself. Same tables, same
/// DDL, one connection  no duplication, no version flapping.
///
/// [SyncDb] implements it; `OutboxService`/`SyncEngine`/`PullEngine` depend
/// only on this, never on the concrete class.
abstract class SyncSchemaDb {
  $SyncOutboxTable get syncOutbox;
  $SyncMetaTable get syncMeta;

  InsertStatement<T, D> into<T extends Table, D>(TableInfo<T, D> table);
  UpdateStatement<Tbl, R> update<Tbl extends Table, R>(TableInfo<Tbl, R> table);
  DeleteStatement<T, D> delete<T extends Table, D>(TableInfo<T, D> table);
  SimpleSelectStatement<T, R> select<T extends HasResultSet, R>(
    ResultSetImplementation<T, R> table, {
    bool distinct = false,
  });
  JoinedSelectStatement<T, R> selectOnly<T extends HasResultSet, R>(
    ResultSetImplementation<T, R> table, {
    bool distinct = false,
  });
  Future<T> transaction<T>(
    Future<T> Function() action, {
    bool requireNew = false,
  });
}
