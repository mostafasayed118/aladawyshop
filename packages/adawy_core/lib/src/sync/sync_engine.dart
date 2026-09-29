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
/// (shop_app) — the engine only reports it.
class SyncReport {
  final List<AckedPush> acked;
  final int attempted;
  final int failed;
  const SyncReport({required this.acked, required this.attempted, required this.failed});

  factory SyncReport.empty() => const SyncReport(acked: [], attempted: 0, failed: 0);
}

/// Trigger-driven push engine: drains `pending` outbox rows to the server.
///
/// DECISION (resolves sync-design.md §4 vs §7): `failed` is TERMINAL until a
/// manual retry. Rows still attempting stay `pending` with a climbing
/// `retry_count` — so `pending` alone is sufficient for automatic sync, and
/// the user's retry button (`manualRetry`) is the only way out of `failed`.
/// Consequences enforced below:
/// - eligibility = `pending` ONLY (`failed` never selected, §4's
///   "pending/failed" read as "rows the engine may consider", narrowed here);
/// - no retryable failure can produce `failed` before attempt 10
///   ([OutboxService.markFailed] guarantees it); only rejections do
///   ([OutboxService.markFailedFinal]).
///
/// Trigger rules (sync-design.md §3): ONE batch per trigger — no loops, no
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
/// this method — a wasted trigger is just an empty batch.
///
/// POST has no Dio-level retry by design (see DioFactory): the outbox owns
/// push retries with idempotency keys, and resends are safe — the server
/// dedupes on `Idempotency-Key`.
class SyncEngine {
  /// Max rows pushed per trigger (§4: "e.g. 20").
  static const batchSize = 20;

  /// `backoff[min(retryCount - 1, 3)]` — index 0 applies after the 1st failure.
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

  /// Startup recovery — call ONCE at app open (after auth), before any push.
  Future<int> recover() => outbox.recoverSyncing();

  /// Pushes one batch: oldest eligible rows, one by one. A failed row never
  /// stops the rest of the batch. Returns what happened.
  Future<SyncReport> runPush() async {
    final now = _clock();
    final candidates = await outbox.nextBatch(batchSize);
    final eligible = candidates
        .where((r) => r.status == OutboxStatus.pending && _backoffElapsed(r, now))
        .toList();
    if (eligible.isEmpty) return SyncReport.empty();

    await outbox.markSyncing(eligible.map((r) => r.id));

    final acked = <AckedPush>[];
    var failed = 0;
    for (final row in eligible) {
      final outcome = await transport.push(row);
      switch (outcome) {
        case PushSuccess(:final serverId, :final serverUpdatedAt):
          await outbox.markAcked(row.id);
          acked.add(AckedPush(
            outboxId: row.id,
            serverId: serverId,
            serverUpdatedAt: serverUpdatedAt,
          ));
        case PushFailure(:final message, :final retryable):
          failed++;
          if (retryable) {
            await outbox.markFailed(row.id, message);
          } else {
            await outbox.markFailedFinal(row.id, message);
          }
      }
    }
    return SyncReport(acked: acked, attempted: eligible.length, failed: failed);
  }

  /// The user's retry button: reopens a terminally `failed` row.
  Future<void> manualRetry(String id) => outbox.manualRetry(id);

  /// Pure eligibility check — unit-testable without I/O.
  static bool backoffElapsed(SyncOutboxData row, DateTime now) {
    if (row.retryCount <= 0) return true;
    final backoff = backoffs[(row.retryCount - 1).clamp(0, backoffs.length - 1)];
    final nextAt = DateTime.fromMillisecondsSinceEpoch(row.updatedAt).add(backoff);
    return !now.isBefore(nextAt);
  }

  bool _backoffElapsed(SyncOutboxData row, DateTime now) => backoffElapsed(row, now);
}
