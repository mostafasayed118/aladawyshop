import 'dart:convert';

import 'package:dio/dio.dart';

import '../logging/adawy_log.dart';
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
  }) : idempotencyKey = key,
       ok = true,
       error = null,
       retryable = false;

  const BatchRowOutcome.failure({
    required String key,
    required this.error,
    this.retryable = false,
  }) : idempotencyKey = key,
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
        PushFailure(:final message, :final retryable) =>
          BatchRowOutcome.failure(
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
      body =
          jsonDecode(row.payloadJson)
              as Object; // strict-casts: dynamic needs the cast.
    } catch (e) {
      // AUDIT 2026-10-04b #3 (sync half): logged code-only — the exception
      // text may quote the payload (FormatException echoes the source), so
      // it stays OUT of the log. The failure message below keeps the
      // pre-existing shape.
      AdawyLog.error(
        'code=sync.bad_payload_json key=${row.idempotencyKey} — '
        'payload_json undecodable; FINAL (no retry)',
        context: 'sync.transport',
      );
      return PushFailure(message: 'bad payload_json: $e', retryable: false);
    }
    try {
      final res = await dio.post<Object>(
        endpoint,
        data: body,
        options: Options(headers: {'Idempotency-Key': row.idempotencyKey}),
      );
      final data = res.data is String
          ? jsonDecode(res.data as String)
          : res.data;
      if (data is Map<String, dynamic> &&
          data['server_id'] is String &&
          data['server_updated_at'] is num) {
        return PushSuccess(
          serverId: data['server_id'] as String,
          serverUpdatedAt: (data['server_updated_at'] as num).toInt(),
        );
      }
      return const PushFailure(
        message: 'bad success payload',
        retryable: false,
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final retryable =
          status == null || status == 408 || status == 429 || status >= 500;
      final label = status == null ? e.type.name : 'HTTP $status';
      if (retryable) {
        AdawyLog.warning(
          'code=sync.push_transport_failed verdict=retryable detail=$label '
          'key=${row.idempotencyKey}',
          context: 'sync.transport',
        );
      } else {
        AdawyLog.error(
          'code=sync.push_transport_failed verdict=final detail=$label '
          'key=${row.idempotencyKey}',
          context: 'sync.transport',
        );
      }
      return PushFailure(message: '$label: ${e.message}', retryable: retryable);
    }
  }

  // ── Batch wire impl (TASK 31; server v11 contract, proven TASK 30) ───────

  /// Row-verdict error prefixes the server classifies as FINAL — the exact
  /// mirror of the v16 `FINAL_ROW_ERROR` regex in `push_outbox_batch`.
  /// Anything else (or an unreadable error) is treated as RETRYABLE: only
  /// KNOWN-final strings park a row terminally, never a silent guess.
  /// SHOP-CLOSE-LOOP (v14): `invalid_coupon:<code>` (unknown/expired code,
  /// code echoed back) and bare `invalid_coupon` (malformed — fails the
  /// regex the server validates) join as FINAL; `invalid_delivery` (either
  /// text over the 280 cap) likewise. B10-1 (v15): `invalid_customer`.
  /// B11-6 (v16): `quote_not_editable` (the update editor's collapse token)
  /// + `unsupported_type` (unknown payload type — never succeeds on retry).
  /// Exact mirror of the server regex — update both together.
  static final RegExp finalRowError = RegExp(
    r'^(invalid_lines|unknown_product:|company_mismatch|not_a_member|missing_key|invalid_row|invalid_batch|invalid_coupon:|invalid_coupon|invalid_delivery|invalid_customer|quote_not_editable|unsupported_type)',
  );

  /// Pushes one CHUNK as a single POST of a JSON ARRAY:
  /// `[{"key": <idempotency_key>, "payload": <decoded payload_json>}, ...]`
  ///
  /// The server (v11) answers HTTP 200 ALWAYS for a structurally valid array
  /// with one verdict per row — `{key, ok, server_id, server_updated_at,
  /// error, retryable}` — so 200 carries per-row errors; batch-level
  /// statuses stay reserved for request-level problems (network / 408 /
  /// 429 / 5xx → [BatchPushOutcome.retryable]; other 4xx →
  /// [BatchPushOutcome.rejected]).
  ///
  /// Verdict correlation is BY `key` (TASK 27 risk #1 — never by index):
  /// response entries are keyed into a map, then assembled back in REQUEST
  /// order. A submitted row with no verdict comes back as a RETRYABLE
  /// `missing_row_verdict` (resending is safe — per-row server dedup on
  /// `quotes.id`), never silently acked.
  ///
  /// Classification is LOCAL, from the server's error string through
  /// [finalRowError] (same classes as v11 — the wire's `retryable` flag is
  /// redundant by construction and not trusted). A row whose local
  /// `payload_json` cannot be decoded gets its own FINAL `bad payload_json`
  /// verdict and never blocks its siblings; if NO row survives decoding, no
  /// request is sent at all (mirrors the legacy path). Never throws.
  @override
  Future<BatchPushOutcome> pushBatch(List<SyncOutboxData> rows) async {
    if (rows.isEmpty) return const BatchPushOutcome.ok([]);

    final encoded = <Map<String, Object?>>[];
    final preFinal = <String, BatchRowOutcome>{};
    for (final row in rows) {
      try {
        encoded.add({
          'key': row.idempotencyKey,
          'payload': jsonDecode(row.payloadJson) as Object,
        });
      } catch (e) {
        // Code-only log — same payload-quoting hazard as push() above.
        AdawyLog.error(
          'code=sync.bad_payload_json key=${row.idempotencyKey} — '
          'payload_json undecodable; FINAL verdict',
          context: 'sync.transport',
        );
        preFinal[row.idempotencyKey] = BatchRowOutcome.failure(
          key: row.idempotencyKey,
          error: 'bad payload_json: $e',
        );
      }
    }
    if (encoded.isEmpty) {
      return BatchPushOutcome.ok([
        for (final r in rows) preFinal[r.idempotencyKey]!,
      ]);
    }

    final Object data;
    try {
      final res = await dio.post<Object>(endpoint, data: encoded);
      data = res.data is String
          ? jsonDecode(res.data as String) as Object
          : res.data as Object;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final retryable =
          status == null || status == 408 || status == 429 || status >= 500;
      final label = status == null ? e.type.name : 'HTTP $status';
      final message = '$label: ${e.message}';
      if (retryable) {
        AdawyLog.warning(
          'code=sync.batch_transport_failed verdict=retryable detail=$label '
          'rows=${rows.length}',
          context: 'sync.transport',
        );
      } else {
        AdawyLog.error(
          'code=sync.batch_transport_failed verdict=rejected detail=$label '
          'rows=${rows.length}',
          context: 'sync.transport',
        );
      }
      return retryable
          ? BatchPushOutcome.retryable(message)
          : BatchPushOutcome.rejected(message);
    } catch (e) {
      // A 2xx (or transport glitch) with an unreadable body is a contract
      // bug, not a transient — but only the PARSING failed here; the server
      // may or may not have committed, so the safe verdict is retryable
      // (resends dedup). Never throw (contract, TASK 28).
      AdawyLog.error(
        'code=sync.bad_batch_envelope — response body undecodable; '
        'retryable (resends dedup)',
        context: 'sync.transport',
      );
      return BatchPushOutcome.retryable('bad batch envelope: $e');
    }

    if (data is! List) {
      return const BatchPushOutcome.rejected(
        'bad batch envelope: expected array',
      );
    }
    final byKey = <String, BatchRowOutcome>{};
    for (final entry in data) {
      if (entry is! Map) continue;
      final key = entry['key'];
      if (key is! String || key.isEmpty) continue;
      if (entry['ok'] == true) {
        final sid = entry['server_id'];
        final sua = entry['server_updated_at'];
        byKey[key] = (sid is String && sid.isNotEmpty && sua is num)
            ? BatchRowOutcome.success(
                key: key,
                serverId: sid,
                serverUpdatedAt: sua.toInt(),
              )
            : BatchRowOutcome.failure(key: key, error: 'bad ok verdict shape');
      } else {
        final err = entry['error'];
        final msg = err is String && err.isNotEmpty
            ? err
            : 'row error unreadable';
        byKey[key] = BatchRowOutcome.failure(
          key: key,
          error: msg,
          retryable: !finalRowError.hasMatch(msg),
        );
      }
    }

    final verdicts = <BatchRowOutcome>[];
    for (final row in rows) {
      final pre = preFinal[row.idempotencyKey];
      if (pre != null) {
        verdicts.add(pre);
        continue;
      }
      final v = byKey[row.idempotencyKey];
      verdicts.add(
        v ??
            BatchRowOutcome.failure(
              key: row.idempotencyKey,
              error: 'missing_row_verdict',
              retryable: true,
            ),
      );
    }
    return BatchPushOutcome.ok(verdicts);
  }
}
