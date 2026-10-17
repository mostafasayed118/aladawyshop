import 'dart:convert';

import '../logging/adawy_log.dart';
import 'outbox_service.dart';
import 'sync_db.dart';
import 'sync_transport.dart';

/// One confirmed push: which outbox row ↔ which server record.
class AckedPush {
  final String outboxId;
  final String serverId;
  final int serverUpdatedAt;
  const AckedPush({
    required this.outboxId,
    required this.serverId,
    required this.serverUpdatedAt,
  });
}

/// What one [SyncEngine.runPush] trigger did. Persisting the
/// outbox↔server id mapping into the app's own tables is the repo's job
/// (shop_app)  the engine only reports it.
class SyncReport {
  final List<AckedPush> acked;
  final int attempted;
  final int failed;
  const SyncReport({
    required this.acked,
    required this.attempted,
    required this.failed,
  });

  factory SyncReport.empty() =>
      const SyncReport(acked: [], attempted: 0, failed: 0);
}

/// Trigger-driven push engine: drains `pending` outbox rows to the server.
///
/// DECISION (resolves sync-design.md §4 vs §7): `failed` is TERMINAL until a
/// manual retry. Rows still attempting stay `pending` with a climbing
/// `retry_count`  so `pending` alone is sufficient for automatic sync, and
/// the user's retry button (`manualRetry`) is the only way out of `failed`.
/// Consequences enforced below:
/// - eligibility = `pending` ONLY (`failed` never selected, §4's
///   "pending/failed" read as "rows the engine may consider", narrowed here);
/// - no retryable failure can produce `failed` before attempt 10
///   ([OutboxService.markFailed] guarantees it); only rejections do
///   ([OutboxService.markFailedFinal]).
///
/// Trigger rules (sync-design.md §3): ONE batch per trigger  no loops, no
/// timers, no background work inside this class. Callers ([SyncEngine.runPush]
/// per app-open / connectivity-regain / pull-to-refresh / debounced write)
/// own the scheduling. `recover()` runs ONCE at app open (after auth) before
/// any push; [runPush] itself never touches `syncing` rows (it only ever
/// sees what `nextBatch` returns: `pending`/`failed`, further narrowed to
/// `pending` here).
///
/// Backoff WITHOUT sleeping: a `pending` row with `retryCount > 0` is
/// eligible only after `updated_at + backoff[min(retryCount - 1, 3)]`, with
/// backoffs `[2s, 8s, 30s, 5min]`. The wait happens between triggers, not in
/// this method  a wasted trigger is just an empty batch.
///
/// POST has no Dio-level retry by design (see DioFactory): the outbox owns
/// push retries with idempotency keys, and resends are safe  the server
/// dedupes on `Idempotency-Key`.
class SyncEngine {
  /// Max rows pushed per trigger (§4: "e.g. 20").
  static const batchSize = 20;

  /// Estimated-bytes ceiling per batch REQUEST (TASK 28): payload_json UTF-8
  /// lengths summed. 48KB stays conservatively under the server's 64KB body
  /// cap even after envelope + per-row key overhead.
  static const maxBatchBytes = 48 * 1024;

  /// `backoff[min(retryCount - 1, 3)]`  index 0 applies after the 1st failure.
  static const backoffs = [
    Duration(seconds: 2),
    Duration(seconds: 8),
    Duration(seconds: 30),
    Duration(minutes: 5),
  ];

  final OutboxService outbox;
  final SyncTransport transport;
  final DateTime Function() _clock;

  SyncEngine({
    required this.outbox,
    required this.transport,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Startup recovery  call ONCE at app open (after auth), before any push.
  Future<int> recover() => outbox.recoverSyncing();

  /// Pushes one batch: oldest eligible rows, batched per [chunkRows] and sent
  /// with per-row autonomy (TASK 28)  a failed row never stops the rest.
  /// Verdicts are applied per row, correlated by `idempotency_key` (NEVER by
  /// index). A whole-batch retryable verdict (network/429/5xx) sends every
  /// row of that chunk to [OutboxService.markFailed]; an envelope-final
  /// verdict (400/422) parks every row via [OutboxService.markFailedFinal].
  /// Returns what happened.
  Future<SyncReport> runPush() async {
    final now = _clock();
    final candidates = await outbox.nextBatch(batchSize);
    final eligible = candidates
        .where(
          (r) => r.status == OutboxStatus.pending && _backoffElapsed(r, now),
        )
        .toList();
    if (eligible.isEmpty) return SyncReport.empty();

    await outbox.markSyncing(eligible.map((r) => r.id));

    final acked = <AckedPush>[];
    var failed = 0;
    try {
      for (final chunk in chunkRows(eligible)) {
        final outcome = await transport.pushBatch(chunk);
        switch (outcome.status) {
          case BatchPushStatus.ok:
            failed += await _applyOkVerdicts(chunk, outcome, acked);
          case BatchPushStatus.retryable:
            failed += chunk.length;
            await outbox.markFailedAll(
              chunk.map((row) => row.id),
              outcome.message ?? 'batch_retryable',
            );
          case BatchPushStatus.rejected:
            failed += chunk.length;
            await outbox.markFailedFinalAll(
              chunk.map((row) => row.id),
              outcome.message ?? 'batch_rejected',
            );
        }
      }
    } catch (_) {
      // C-AUD-4: a throw inside the sweep (a drift/DB failure, or a
      // contract-violating transport  pushBatch promises never to throw)
      // must never strand the in-flight rows in `syncing`: invisible to the
      // pending counter and skipped by nextBatch until the next recover().
      // Best-effort park through the per-row retry semantics (failed at
      // maxAttempts, else back to pending = visible), then rethrow the
      // original  the caller's existing catch surfaces it.
      try {
        await outbox.markFailedAll(
          eligible.map((r) => r.id),
          'push_sweep_failed',
        );
      } catch (_) {
        AdawyLog.error(
          'code=sync.push_sweep_park_failed  markFailedAll threw while '
          'parking a failed sweep; rows stay syncing until recover()',
          context: 'sync.engine',
        );
      }
      rethrow;
    }
    return SyncReport(acked: acked, attempted: eligible.length, failed: failed);
  }

  /// Applies the per-row verdicts of an accepted envelope: correlates by
  /// idempotency key (never position), batches the ack update, and returns
  /// the failed count. Extracted from [runPush] to keep its sweep shallow.
  Future<int> _applyOkVerdicts(
    List<SyncOutboxData> chunk,
    BatchPushOutcome outcome,
    List<AckedPush> acked,
  ) async {
    // Correlate by key, never by position (TASK 27 risk #1).
    final byKey = {for (final v in outcome.rows) v.idempotencyKey: v};
    // TASK 34-P4: acks batch into ONE update after the verdict sweep
    // (was: one UPDATE per acked row inside the loop).
    final ackedIds = <String>[];
    var failed = 0;
    for (final row in chunk) {
      final verdict = byKey[row.idempotencyKey];
      if (verdict == null) {
        // A submitted row got no verdict (contract gap): resending is safe
        // (server dedups per row), so retry  never silently ack.
        failed++;
        await outbox.markFailed(row.id, 'missing_row_verdict');
      } else if (verdict.ok) {
        ackedIds.add(row.id);
        acked.add(
          AckedPush(
            outboxId: row.id,
            serverId: verdict.serverId!,
            serverUpdatedAt: verdict.serverUpdatedAt!,
          ),
        );
      } else if (verdict.retryable) {
        failed++;
        await outbox.markFailed(row.id, verdict.error ?? 'row_retryable');
      } else {
        failed++;
        await outbox.markFailedFinal(row.id, verdict.error ?? 'row_final');
      }
    }
    await outbox.markAckedAll(ackedIds);
    return failed;
  }

  /// Splits eligible rows into batch REQUESTS: at most [batchSize] rows AND
  /// under [maxBatchBytes] estimated bytes per request; overflow spills into
  /// further chunks in the SAME drain cycle. A single row over the ceiling
  /// still ships alone (liveness  the server judges it on its own merits,
  /// exactly like the legacy path).
  static List<List<SyncOutboxData>> chunkRows(List<SyncOutboxData> rows) {
    final chunks = <List<SyncOutboxData>>[];
    var current = <SyncOutboxData>[];
    var bytes = 0;
    for (final row in rows) {
      final rowBytes = utf8.encode(row.payloadJson).length;
      if (current.isNotEmpty &&
          (current.length >= batchSize || bytes + rowBytes > maxBatchBytes)) {
        chunks.add(current);
        current = <SyncOutboxData>[];
        bytes = 0;
      }
      current.add(row);
      bytes += rowBytes;
    }
    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  /// The user's retry button: reopens a terminally `failed` row.
  Future<void> manualRetry(String id) => outbox.manualRetry(id);

  /// Pure eligibility check  unit-testable without I/O.
  static bool backoffElapsed(SyncOutboxData row, DateTime now) {
    if (row.retryCount <= 0) return true;
    final backoff =
        backoffs[(row.retryCount - 1).clamp(0, backoffs.length - 1)];
    final nextAt = DateTime.fromMillisecondsSinceEpoch(
      row.updatedAt,
    ).add(backoff);
    return !now.isBefore(nextAt);
  }

  bool _backoffElapsed(SyncOutboxData row, DateTime now) =>
      backoffElapsed(row, now);
}
