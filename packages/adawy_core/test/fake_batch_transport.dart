import 'package:adawy_core/adawy_core.dart';

/// Test-only BATCH transport (TASK 28): a scripted fake batch server.
/// Records every chunk per `pushBatch` call and answers via [handler];
/// with no handler it echoes a success verdict per row keyed by the row's
/// idempotency key (server_id derived from `entity_id` for assertions).
class FakeBatchTransport extends SyncTransport {
  /// Recorded chunks — one entry per `pushBatch` call, in call order.
  final List<List<SyncOutboxData>> batchCalls = [];

  /// Legacy single-row calls (default `pushBatch` fallback never hits this).
  final List<SyncOutboxData> calls = [];

  /// Scripted answer for the next call. Mutable so tests can swap behavior
  /// between drain cycles (e.g. 429 then success).
  Future<BatchPushOutcome> Function(List<SyncOutboxData> chunk)? handler;

  FakeBatchTransport({this.handler});

  @override
  Future<PushOutcome> push(SyncOutboxData row) async {
    calls.add(row);
    return const PushSuccess(serverId: 'srv', serverUpdatedAt: 1);
  }

  @override
  Future<BatchPushOutcome> pushBatch(List<SyncOutboxData> rows) async {
    batchCalls.add(List.of(rows));
    final h = handler;
    if (h != null) return h(rows);
    return BatchPushOutcome.ok([
      for (final r in rows)
        BatchRowOutcome.success(
          key: r.idempotencyKey,
          serverId: 'srv-${r.entityId}',
          serverUpdatedAt: 42,
        ),
    ]);
  }
}
