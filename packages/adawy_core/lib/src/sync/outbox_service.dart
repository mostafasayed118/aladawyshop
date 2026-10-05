import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

// ignore_for_file: prefer_initializing_formals — public `db`/`company` params
// feed private `_db`/`_company` fields (tenant isolation by construction);
// `this._db` would force callers to pass private names.
import '../net/company_config.dart';
import 'sync_db.dart';
import 'sync_schema.dart';

/// Storage owner of the sync outbox + pull cursors (sync-design.md §2–§5).
///
/// Takes [CompanyConfig] in the constructor and filters EVERY query by its
/// `company_id` — tenant isolation by construction, not by discipline
/// (multitenancy.md §5). No networking, no Dio, no scheduling here: the push
/// engine with backoff is a separate task; POST retry lives in the outbox,
/// never in the Dio layer.
///
/// Transaction rule: [enqueue] opens no transaction itself — call it inside
/// [db].transaction together with the local write so both commit or roll
/// back as one (§2). Drift has no nested transactions.
class OutboxService {
  /// Attempts before a row is parked as [OutboxStatus.failed] (sync-design §7).
  static const maxAttempts = 10;

  final SyncSchemaDb _db;
  final CompanyConfig _company;
  final DateTime Function() _clock;
  final String Function() _newId;

  OutboxService({
    required SyncSchemaDb db,
    required CompanyConfig company,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _db = db,
       _company = company,
       _clock = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  /// Company this service instance is bound to.
  String get companyId => _company.companyId;

  /// Rows awaiting push for this company (`pending` only — `failed` is
  /// terminal until manual retry, `syncing` is in-flight).
  ///
  /// Uses `COUNT(*)` server-side: the old `get().then(length)` fetched every
  /// row payload on each call and pushed full lists into [watchPendingCount].
  Future<int> pendingCount() async {
    final count = _db.syncOutbox.id.count();
    final row =
        await (_db.selectOnly(_db.syncOutbox)
              ..addColumns([count])
              ..where(
                _db.syncOutbox.companyId.equals(companyId) &
                    _db.syncOutbox.status.equals(OutboxStatus.pending.name),
              ))
            .getSingleOrNull();
    return row?.read(count) ?? 0;
  }

  /// Live version of [pendingCount] — drives the sync UI counter (§8).
  /// Emits the count only, never the row list.
  Stream<int> watchPendingCount() {
    final count = _db.syncOutbox.id.count();
    final query = _db.selectOnly(_db.syncOutbox)
      ..addColumns([count])
      ..where(
        _db.syncOutbox.companyId.equals(companyId) &
            _db.syncOutbox.status.equals(OutboxStatus.pending.name),
      );
    return query.watch().map((rows) => rows.firstOrNull?.read(count) ?? 0);
  }

  /// TASK 33-S3: rows parked as terminally `failed` for this company (§7).
  /// Counted separately from [pendingCount] because `failed` never re-enters
  /// the auto-push stream — only the user's retry moves it, so hiding it in
  /// the pending counter would make a stranded quote read as all-clear.
  Future<int> failedCount() async {
    final count = _db.syncOutbox.id.count();
    final row =
        await (_db.selectOnly(_db.syncOutbox)
              ..addColumns([count])
              ..where(
                _db.syncOutbox.companyId.equals(companyId) &
                    _db.syncOutbox.status.equals(OutboxStatus.failed.name),
              ))
            .getSingleOrNull();
    return row?.read(count) ?? 0;
  }

  /// Live version of [failedCount] — drives the sync banner's failed line.
  Stream<int> watchFailedCount() {
    final count = _db.syncOutbox.id.count();
    final query = _db.selectOnly(_db.syncOutbox)
      ..addColumns([count])
      ..where(
        _db.syncOutbox.companyId.equals(companyId) &
            _db.syncOutbox.status.equals(OutboxStatus.failed.name),
      );
    return query.watch().map((rows) => rows.firstOrNull?.read(count) ?? 0);
  }

  /// Ids of terminally `failed` rows, oldest first — the input for a bulk
  /// [manualRetry] sweep (SyncCubit.retryFailed).
  Future<List<String>> failedIds() {
    final query = _db.select(_db.syncOutbox)
      ..where(
        (t) =>
            t.companyId.equals(companyId) &
            t.status.equals(OutboxStatus.failed.name),
      )
      ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]);
    return query.map((r) => r.id).get();
  }

  /// Exposed so app code can wrap its write + [enqueue] in one transaction.
  SyncSchemaDb get db => _db;

  int _nowMs() => _clock().millisecondsSinceEpoch;

  /// Inserts one `pending` row. Generates `id` + `idempotency_key` (uuid v4)
  /// exactly once — the key is never rewritten afterwards.
  Future<SyncOutboxData> enqueue({
    required String entityType,
    required String entityId,
    required SyncOperation operation,
    required String payloadJson,
  }) async {
    final now = _nowMs();
    final row = SyncOutboxCompanion.insert(
      id: _newId(),
      companyId: companyId,
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payloadJson: payloadJson,
      idempotencyKey: _newId(),
      status: OutboxStatus.pending,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.syncOutbox).insert(row);
    return (_db.select(
      _db.syncOutbox,
    )..where((t) => t.id.equals(row.id.value))).getSingle();
  }

  /// Startup recovery (§3): crash-orphaned `syncing` rows go back to
  /// `pending`. `acked` rows are never touched. Scoped to our company.
  Future<int> recoverSyncing() {
    return (_db.update(_db.syncOutbox)..where(
          (t) =>
              t.companyId.equals(companyId) &
              t.status.equals(OutboxStatus.syncing.name),
        ))
        .write(
          SyncOutboxCompanion(
            status: const Value(OutboxStatus.pending),
            updatedAt: Value(_nowMs()),
          ),
        );
  }

  /// Oldest N `pending`/`failed` rows by `created_at`, our company only (§4).
  Future<List<SyncOutboxData>> nextBatch(int n) {
    final query = _db.select(_db.syncOutbox)
      ..where(
        (t) =>
            t.companyId.equals(companyId) &
            t.status.isIn([
              OutboxStatus.pending.name,
              OutboxStatus.failed.name,
            ]),
      )
      ..orderBy([(t) => OrderingTerm(expression: t.createdAt)])
      ..limit(n);
    return query.get();
  }

  /// Marks rows as in-flight. Callers pass ids from [nextBatch].
  Future<void> markSyncing(Iterable<String> ids) => _updateStatus(
    ids.toList(),
    const SyncOutboxCompanion(status: Value(OutboxStatus.syncing)),
  );

  /// Server confirmed the row (`server_id` mapping lives in the app table).
  Future<void> markAcked(String id) => _updateStatus([
    id,
  ], const SyncOutboxCompanion(status: Value(OutboxStatus.acked)));

  /// TASK 34-P4: batched [markAcked] — ONE update for a whole chunk of
  /// server-confirmed rows (same patch, same `updated_at` refresh). Additive;
  /// the single-row method stays for one-off callers.
  Future<void> markAckedAll(Iterable<String> ids) {
    final idList = ids.toList();
    if (idList.isEmpty) return Future.value();
    return _updateStatus(
      idList,
      const SyncOutboxCompanion(status: Value(OutboxStatus.acked)),
    );
  }

  /// Records a failed attempt: `retry_count + 1` + `last_error`. At
  /// [maxAttempts] the row parks as `failed` for manual retry (§7);
  /// otherwise it returns to `pending` for the next trigger.
  Future<SyncOutboxData> markFailed(String id, String error) async {
    final current = await _ownRow(id);
    final retries = current.retryCount + 1;
    final status = retries >= maxAttempts
        ? OutboxStatus.failed
        : OutboxStatus.pending;
    await _updateStatus(
      [id],
      SyncOutboxCompanion(
        status: Value(status),
        retryCount: Value(retries),
        lastError: Value(error),
      ),
    );
    return _ownRow(id);
  }

  /// Parks a row as terminally `failed` WITHOUT touching `retry_count` —
  /// for rejections that retrying can never fix (e.g. HTTP 400). The row
  /// waits for the user's retry button; auto-push never selects it.
  Future<void> markFailedFinal(String id, String error) => _updateStatus(
    [id],
    SyncOutboxCompanion(
      status: const Value(OutboxStatus.failed),
      lastError: Value(error),
    ),
  );

  /// TASK 34-P4 batch-note style: batched [markFailedFinal] — ONE update for
  /// a whole chunk of rejected rows (envelope-level rejection: every row in
  /// the chunk shares one uniform message). Additive; the single-row method
  /// stays for the per-row verdict sweep (distinct errors).
  Future<void> markFailedFinalAll(Iterable<String> ids, String error) {
    final idList = ids.toList();
    if (idList.isEmpty) return Future.value();
    return _updateStatus(
      idList,
      SyncOutboxCompanion(
        status: const Value(OutboxStatus.failed),
        lastError: Value(error),
      ),
    );
  }

  /// Batched [markFailed] — preserves the per-row semantics (`retry_count
  /// + 1`; `failed` at [maxAttempts], else back to `pending`) with minimal
  /// statements: ONE scoped select for the whole chunk, then one isIn update
  /// per `(status, retryCount)` group. Typical chunk = 1-2 statements.
  /// Additive; the single-row method stays for the verdict sweep.
  Future<void> markFailedAll(Iterable<String> ids, String error) async {
    final idList = ids.toList();
    if (idList.isEmpty) return;
    final query = _db.select(_db.syncOutbox)
      ..where((t) => t.companyId.equals(companyId) & t.id.isIn(idList));
    final rows = await query.get();
    final groups = <(OutboxStatus, int), List<String>>{};
    for (final row in rows) {
      final retries = row.retryCount + 1;
      final status = retries >= maxAttempts
          ? OutboxStatus.failed
          : OutboxStatus.pending;
      groups.putIfAbsent((status, retries), () => []).add(row.id);
    }
    for (final entry in groups.entries) {
      await _updateStatus(
        entry.value,
        SyncOutboxCompanion(
          status: Value(entry.key.$1),
          retryCount: Value(entry.key.$2),
          lastError: Value(error),
        ),
      );
    }
  }

  /// The user's "retry" button: `failed` → `pending` + `retry_count` reset.
  /// The `idempotency_key` never changes (it never does, anywhere).
  /// No-op unless the row is currently `failed` — double-tap safe.
  Future<void> manualRetry(String id) {
    return (_db.update(_db.syncOutbox)..where(
          (t) =>
              t.companyId.equals(companyId) &
              t.id.equals(id) &
              t.status.equals(OutboxStatus.failed.name),
        ))
        .write(
          SyncOutboxCompanion(
            status: const Value(OutboxStatus.pending),
            retryCount: const Value(0),
            lastError: const Value(null),
            updatedAt: Value(_nowMs()),
          ),
        );
  }

  Future<void> _updateStatus(List<String> ids, SyncOutboxCompanion patch) {
    return (_db.update(_db.syncOutbox)
          ..where((t) => t.companyId.equals(companyId) & t.id.isIn(ids)))
        .write(patch.copyWith(updatedAt: Value(_nowMs())));
  }

  Future<SyncOutboxData> _ownRow(String id) {
    return (_db.select(_db.syncOutbox)
          ..where((t) => t.companyId.equals(companyId) & t.id.equals(id)))
        .getSingle();
  }

  /// True when a non-`acked` outbox row exists for this local entity.
  /// Transactional pull uses it to skip server records the device still
  /// owns (§5: "local is newer until acked"). Scoped to our company.
  Future<bool> hasPendingOutbox({
    required String entityType,
    required String entityId,
  }) async {
    final row =
        await (_db.selectOnly(_db.syncOutbox)
              ..addColumns([_db.syncOutbox.id])
              ..where(
                _db.syncOutbox.companyId.equals(companyId) &
                    _db.syncOutbox.entityType.equals(entityType) &
                    _db.syncOutbox.entityId.equals(entityId) &
                    _db.syncOutbox.status.equals(OutboxStatus.acked.name).not(),
              ))
            .getSingleOrNull();
    return row != null;
  }

  // ── sync_meta (§5) ──

  /// Timestamp half of the pull cursor. Kept for compatibility with scopes
  /// that page on a unique key; new scopes should use [setPullCursor] so the
  /// id tie-breaker travels with it.
  Future<void> setLastPull(String scope, int timestampMs) {
    return _db
        .into(_db.syncMeta)
        .insertOnConflictUpdate(
          SyncMetaCompanion.insert(scope: scope, lastPullAt: timestampMs),
        );
  }

  Future<int?> getLastPull(String scope) async {
    final row = await (_db.select(
      _db.syncMeta,
    )..where((t) => t.scope.equals(scope))).getSingleOrNull();
    return row?.lastPullAt;
  }

  /// Full composite cursor: `(timestampMs, rowId)`. Written in the SAME
  /// transaction as the page apply (§5), so a crash mid-pull resumes from the
  /// last committed page instead of losing the tied rows.
  Future<void> setPullCursor(String scope, int timestampMs, String rowId) {
    return _db
        .into(_db.syncMeta)
        .insertOnConflictUpdate(
          SyncMetaCompanion.insert(
            scope: scope,
            lastPullAt: timestampMs,
            lastPullId: Value(rowId),
          ),
        );
  }

  /// Reads both halves. Returns `0` / `''` for a scope that has never pulled,
  /// which is exactly the "match everything" position for the server.
  Future<(int, String)> getPullCursor(String scope) async {
    final row = await (_db.select(
      _db.syncMeta,
    )..where((t) => t.scope.equals(scope))).getSingleOrNull();
    return (row?.lastPullAt ?? 0, row?.lastPullId ?? '');
  }
}
