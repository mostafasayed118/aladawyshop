import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_pull_transport.dart';

/// Serves a RAW string body (ResponseType.plain on the Dio under test), so
/// every fetch rides the transport's string-decode seam (C-AUD-3: compute).
class _StringBodyAdapter implements HttpClientAdapter {
  _StringBodyAdapter(this.body);

  final String body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    body,
    200,
    headers: {
      Headers.contentTypeHeader: ['text/plain'],
    },
  );

  @override
  void close({bool force = false}) {}
}

DioRpcPullTransport _transport(String body) {
  final dio = Dio(BaseOptions(baseUrl: 'https://sync.test'))
    ..options.responseType = ResponseType.plain
    ..httpClientAdapter = _StringBodyAdapter(body);
  return DioRpcPullTransport(
    dio: dio,
    endpoint: '/rest/v1/rpc/pull',
    companyId: 'supplies',
  );
}

void main() {
  late SyncDb db;
  late OutboxService svc;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    svc = OutboxService(db: db, company: CompanyConfig('supplies'));
  });

  tearDown(() => db.close());

  group('transport loudness (C-AUD-1, string-body path)', () {
    test('a page holding a non-map entry throws malformed-record', () async {
      final transport = _transport('[{"a":1},"corrupt"]');
      await expectLater(
        transport.fetchPage(scope: 's', since: 0, limit: 10, offset: 0),
        throwsA(
          isA<PullException>().having(
            (e) => e.message,
            'message',
            'malformed record: expected an object',
          ),
        ),
      );
    });

    test('an ALL-non-map page throws (never reads as end-of-data)', () async {
      final transport = _transport('["x","y"]');
      await expectLater(
        transport.fetchPage(scope: 's', since: 0, limit: 10, offset: 0),
        throwsA(isA<PullException>()),
      );
    });

    test('a genuinely-empty list stays a legitimate end-of-data', () async {
      final transport = _transport('[]');
      final page = await transport.fetchPage(
        scope: 's',
        since: 0,
        limit: 10,
        offset: 0,
      );
      expect(page.records, isEmpty);
    });

    test(
      'a valid string body decodes OFF the main isolate (compute)',
      () async {
        final transport = _transport('[{"a":1},{"b":2}]');
        final page = await transport.fetchPage(
          scope: 's',
          since: 0,
          limit: 10,
          offset: 0,
        );
        expect(page.records, [
          {'a': 1},
          {'b': 2},
        ]);
      },
    );

    test('an undecodable string body stays expected-a-list loud', () async {
      final transport = _transport('not json at all{');
      await expectLater(
        transport.fetchPage(scope: 's', since: 0, limit: 10, offset: 0),
        throwsA(
          isA<PullException>().having(
            (e) => e.message,
            'message',
            'expected a JSON list page',
          ),
        ),
      );
    });
  });

  group('engine loudness through a fake transport', () {
    test(
      'a malformed page throws: no cursor advance, next trigger repeats',
      () async {
        final transport = FakePullTransport(
          (scope, since, offset) =>
              throw const PullException('malformed record: expected an object'),
        );
        final engine = PullEngine(outbox: svc, transport: transport);

        await expectLater(
          engine.pullScope(scope: 's', apply: (_) async {}),
          throwsA(isA<PullException>()),
        );
        expect(await svc.getLastPull('s'), isNull);

        // The cursor never advanced past the corrupt page: the next trigger
        // re-queries the SAME window head (repeats, never skips).
        await expectLater(
          engine.pullScope(scope: 's', apply: (_) async {}),
          throwsA(isA<PullException>()),
        );
        expect(transport.calls.map((c) => c['since']), [0, 0]);
      },
    );

    test(
      'cursor guard: a non-String server_id is skipped from cursor selection',
      () async {
        final applied = <Map<String, dynamic>>[];
        final transport = FakePullTransport((scope, since, offset) {
          if (since == 0) {
            return PullPage([
              const {'server_id': 'a', 'server_updated_at': 50},
              // Pre-fix this threw a raw TypeError past the PullException
              // contract; now it is skipped from the cursor only.
              const {'server_id': 123, 'server_updated_at': 99},
              // A MISSING/null id keeps the legacy '' tie-breaker: the
              // cursor is timestamp-only for it (products-scope shape).
              const {'server_updated_at': 98},
            ]);
          }
          return const PullPage([]);
        });
        final engine = PullEngine(outbox: svc, transport: transport);

        final report = await engine.pullScope(
          scope: 's',
          apply: (records) async => applied.addAll(records),
        );

        // (99, int) skipped; the max is the null-id row's timestamp-only
        // (98, ''), not the valid row's (50, 'a').
        expect(report.cursor, 98);
        expect(await svc.getLastPull('s'), 98);
        expect(applied.length, 3, reason: 'the guard scopes the cursor only');
      },
    );
  });
}
