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
  }) async {
    calls++;
    // Documented server (T11 §10): only records newer than `since` come back,
    // so the engine terminates on the first empty window.
    final fresh = (onFetch?.call() ?? const []).where(
      (r) => ((r['server_updated_at'] as num?) ?? 0) > since,
    ).toList();
    return PullPage(fresh);
  }
}
