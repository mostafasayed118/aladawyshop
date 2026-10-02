import 'package:adawy_core/adawy_core.dart';

/// Test-only transport: records call order, plays a per-row script.
/// Never exported from the package barrel.
class FakeSyncTransport extends SyncTransport {
  final List<SyncOutboxData> calls = [];
  final Map<String, PushOutcome> script;
  final PushOutcome defaultOutcome;

  FakeSyncTransport({
    Map<String, PushOutcome>? script,
    this.defaultOutcome = const PushSuccess(
      serverId: 'srv',
      serverUpdatedAt: 1,
    ),
  }) : script = script ?? {};

  @override
  Future<PushOutcome> push(SyncOutboxData row) async {
    calls.add(row);
    return script[row.id] ?? defaultOutcome;
  }
}
