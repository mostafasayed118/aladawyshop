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

/// Sends one outbox row to the server. Implementations own NOTHING else —
/// no batching, no backoff, no state changes. The engine orchestrates.
abstract class SyncTransport {
  Future<PushOutcome> push(SyncOutboxData row);
}

/// POSTs the row's `payload_json` as a JSON object with an `Idempotency-Key`
/// header (server dedupes on it — safe to resend after a crash).
/// `X-Company-ID` comes from the injected Dio's interceptors, not from here.
///
/// Classification: network errors (no HTTP status), 408, 429 and 5xx are
/// [PushFailure.retryable]; any other 4xx is final — retrying a rejected
/// payload only burns the row's 10 attempts. A 2xx with an unreadable body
/// is also final (local/server contract bug, not a transient).
class DioSyncTransport implements SyncTransport {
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
