import 'package:adawy_core/adawy_core.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_transport.dart';

/// Shared fakes for sync tests (no network, no Dio).
class FakePushTransport extends SyncTransport {
  int calls = 0;
  // SYNC-LIVE-HARDEN commit 2: payload capture — assertions on WHAT was
  // pushed (e.g. the receipt edit's update_quote) ride the real engine path.
  final List<String> pushedPayloads = [];
  PushOutcome Function(SyncOutboxData row)? onPush;

  @override
  Future<PushOutcome> push(SyncOutboxData row) async {
    calls++;
    pushedPayloads.add(row.payloadJson);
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

/// QUOTES-LIFECYCLE: fake read-back transport — records calls/ids/token and
/// hands back a scripted map ([onFetch]) or throws [error]. [onFetch] may
/// return a parked Future (Completer) so widget tests gate the refresh.
class FakeQuoteLifecycleTransport implements QuoteLifecycleTransport {
  int calls = 0;
  List<String>? lastIds;
  String? lastToken;
  Future<Map<String, String>> Function(List<String> ids)? onFetch;
  Object? error;

  FakeQuoteLifecycleTransport({this.onFetch, this.error});

  @override
  Future<Map<String, String>> fetchStatuses({
    required List<String> ids,
    required String token,
  }) async {
    calls++;
    lastIds = ids;
    lastToken = token;
    if (error != null) throw error!;
    return onFetch?.call(ids) ?? Future.value(const {});
  }
}
