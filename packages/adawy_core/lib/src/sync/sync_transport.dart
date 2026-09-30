import 'dart:convert';

import 'package:dio/dio.dart';

import 'sync_db.dart';

/// Result of one push attempt for one outbox row.
sealed class PushOutcome {
  const PushOutcome();
}

/// Server stored the row. Carries the mapping the app repo persists
/// (which local record ↔ which `server_id`).
class PushSuccess extends PushOutcome {
  final String serverId;
  final int serverUpdatedAt;
  const PushSuccess({required this.serverId, required this.serverUpdatedAt});
}

/// The attempt failed. [retryable] decides the row's fate: back to `pending`
/// with backoff, or straight to terminal `failed` without burning attempts.
class PushFailure extends PushOutcome {
  final String message;
  final bool retryable;
  const PushFailure({required this.message, required this.retryable});
}

// ── Batch push contract (TASK 28; TASK 27 decisions) ─────────────────────
//
// Per-row autonomy (TASK 27 §3): a valid array envelope ALWAYS answers
// HTTP 200 with one verdict per row — sibling rows never pay for a bad one.
// Batch-level verdicts stay reserved for request-level problems.

/// Verdict for ONE row inside a batch response. Correlation with the
/// submitted outbox row is ALWAYS by [idempotencyKey] — never by index
/// (TASK 27 risk #1: a server may reorder; index matching silently
/// mis-acks).
class BatchRowOutcome {
  final String idempotencyKey;
  final bool ok;
  final String? serverId;
  final int? serverUpdatedAt;

  /// Row-level verdict message (server error code verbatim, e.g.
  /// `invalid_lines`, `unknown_product:<code>`). Null when [ok].
  final String? error;

  /// Row-level transient failure (rare — most transients are batch-level).
  /// Decides between [OutboxService.markFailed] and `markFailedFinal`.
  final bool retryable;

  const BatchRowOutcome({
    required this.idempotencyKey,
    required this.ok,
    this.serverId,
    this.serverUpdatedAt,
    this.error,
    this.retryable = false,
  });

  const BatchRowOutcome.success({
    required String key,
    required this.serverId,
    required this.serverUpdatedAt,
  })  : idempotencyKey = key,
        ok = true,
        error = null,
        retryable = false;

  const BatchRowOutcome.failure({
    required String key,
    required this.error,
    this.retryable = false,
  })  : idempotencyKey = key,
        ok = false,
        serverId = null,
        serverUpdatedAt = null;
}

/// Verdict for one `pushBatch` call.
///
/// - [BatchPushStatus.ok]: the envelope was accepted — [rows] carries the
///   authoritative per-row verdicts (some rows may still be errors).
/// - [BatchPushStatus.retryable]: whole-batch transient failure (network /
///   408 / 429 / 5xx) — the caller retries every row with backoff; resending
///   is safe (per-row server dedup on `quotes.id`).
/// - [BatchPushStatus.rejected]: envelope-level FINAL (400/422 contract bug)
///   — retrying can never fix the shape; every row parks terminally.
enum BatchPushStatus { ok, retryable, rejected }

class BatchPushOutcome {
  final BatchPushStatus status;

  /// Per-row verdicts. Empty unless [status] == [BatchPushStatus.ok].
  final List<BatchRowOutcome> rows;

  /// Batch-level failure message (null when [status] == [BatchPushStatus.ok]).
  final String? message;

  const BatchPushOutcome.ok(this.rows)
      : status = BatchPushStatus.ok,
        message = null;

  const BatchPushOutcome.retryable(this.message)
      : status = BatchPushStatus.retryable,
        rows = const [];

  const BatchPushOutcome.rejected(this.message)
      : status = BatchPushStatus.rejected,
        rows = const [];
}

/// Sends one outbox row to the server. Implementations own NOTHING else —
/// no batching, no backoff, no state changes. The engine orchestrates.
abstract class SyncTransport {
  Future<PushOutcome> push(SyncOutboxData row);

  /// Pushes a CHUNK of rows as one logical operation with per-row autonomy
  /// (TASK 28). The default implementation falls back to the legacy per-row
  /// [push] loop aggregated into [BatchPushOutcome] — every existing
  /// implementation (and the fielded `DioSyncTransport` until its real batch
  /// wire impl lands) keeps correct per-row semantics through this contract.
  /// Implementations must NEVER throw: network-level failures come back as
  /// [BatchPushOutcome.retryable].
  Future<BatchPushOutcome> pushBatch(List<SyncOutboxData> rows) async {
    final verdicts = <BatchRowOutcome>[];
    for (final row in rows) {
      final outcome = await push(row);
      verdicts.add(switch (outcome) {
        PushSuccess(:final serverId, :final serverUpdatedAt) =>
          BatchRowOutcome.success(
            key: row.idempotencyKey,
            serverId: serverId,
            serverUpdatedAt: serverUpdatedAt,
          ),
        PushFailure(:final message, :final retryable) => BatchRowOutcome.failure(
            key: row.idempotencyKey,
            error: message,
            retryable: retryable,
          ),
      });
    }
    return BatchPushOutcome.ok(verdicts);
  }
}

/// POSTs the row's `payload_json` as a JSON object with an `Idempotency-Key`
/// header (server dedupes on it — safe to resend after a crash).
/// `X-Company-ID` comes from the injected Dio's interceptors, not from here.
///
/// Classification: network errors (no HTTP status), 408, 429 and 5xx are
/// [PushFailure.retryable]; any other 4xx is final — retrying a rejected
/// payload only burns the row's 10 attempts. A 2xx with an unreadable body
/// is also final (local/server contract bug, not a transient).
class DioSyncTransport extends SyncTransport {
  final Dio dio;

  /// Full endpoint path (e.g. `/sync/outbox`). Injected — never hardcoded,
  /// never invented here. Supabase/PostgREST wiring happens in the app.
  final String endpoint;

  DioSyncTransport({required this.dio, required this.endpoint});

  @override
  Future<PushOutcome> push(SyncOutboxData row) async {
    final Object body;
    try {
      body = jsonDecode(row.payloadJson) as Object; // strict-casts: dynamic needs the cast.
    } catch (e) {
      return PushFailure(message: 'bad payload_json: $e', retryable: false);
    }
    try {
      final res = await dio.post<Object>(
        endpoint,
        data: body,
        options: Options(headers: {'Idempotency-Key': row.idempotencyKey}),
      );
      final data = res.data is String ? jsonDecode(res.data as String) : res.data;
      if (data is Map<String, dynamic> &&
          data['server_id'] is String &&
          data['server_updated_at'] is num) {
        return PushSuccess(
          serverId: data['server_id'] as String,
          serverUpdatedAt: (data['server_updated_at'] as num).toInt(),
        );
      }
      return const PushFailure(message: 'bad success payload', retryable: false);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final retryable = status == null || status == 408 || status == 429 || status >= 500;
      final label = status == null ? e.type.name : 'HTTP $status';
      return PushFailure(message: '$label: ${e.message}', retryable: retryable);
    }
  }
}
