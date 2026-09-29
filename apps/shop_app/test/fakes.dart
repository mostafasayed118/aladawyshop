import 'package:adawy_core/adawy_core.dart';

/// Shared fakes for sync tests (no network, no Dio).
class FakePushTransport extends SyncTransport {
  int calls = 0;
  PushOutcome Function(SyncOutboxData row)? onPush;

  @override
  Future<PushOutcome> push(SyncOutboxData row) async {
    calls++;
    return onPush?.call(row) ??
        PushSuccess(serverId: 'srv-${row.id}', serverUpdatedAt: 1);
  }
}

class FakePullTransport extends PullTransport {
  int calls = 0;
  List<Map<String, dynamic>> Function()? onFetch;

  @override
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
    String sinceId = '',
  }) async {
    calls++;
    // Documented server: only records strictly after the composite cursor
    // `(updated_at, id)` come back, so the engine terminates on the first
    // empty window AND tied `updated_at` values are not skipped.
    final fresh = (onFetch?.call() ?? const []).where((r) {
      final ts = (r['server_updated_at'] as num?)?.toInt() ?? 0;
      if (ts != since) return ts > since;
      final id = (r['server_id'] ?? '') as String;
      return id.compareTo(sinceId) > 0;
    }).toList();
    return PullPage(fresh);
  }
}
