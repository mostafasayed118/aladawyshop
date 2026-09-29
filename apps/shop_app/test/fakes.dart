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
    if (offset > 0) return PullPage(const []);
    return PullPage(onFetch?.call() ?? const []);
  }
}
