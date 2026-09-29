import 'package:adawy_core/adawy_core.dart';

/// Test-only pull transport: scripted pages + a request log.
/// Never exported from the package barrel.
class FakePullTransport implements PullTransport {
  final PullPage Function(String scope, int since, int offset) script;
  final List<Map<String, Object?>> calls = [];
  final int failOnCall; // 1-based; -1 = never
  int _calls = 0;

  FakePullTransport(this.script, {this.failOnCall = -1});

  @override
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
    String sinceId = '',
  }) async {
    _calls++;
    calls.add({
      'scope': scope,
      'since': since,
      'since_id': sinceId,
      'limit': limit,
      'offset': offset,
    });
    if (_calls == failOnCall) throw const PullException('boom');
    return script(scope, since, offset);
  }
}
