import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Captures the outgoing request, answers with a canned status + body.
class CapturingAdapter implements HttpClientAdapter {
  final int status;
  final String body;
  RequestOptions? seen;

  CapturingAdapter(this.status, [this.body = '{}']);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen = options;
    return ResponseBody.fromString(body, status);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late SyncDb db;
  late OutboxService svc;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    svc = OutboxService(db: db, company: CompanyConfig('supplies'));
  });

  tearDown(() => db.close());

  DioSyncTransport transportFor(CapturingAdapter adapter) {
    final dio = DioFactory.create(
      company: CompanyConfig('supplies'),
      secureStorage: SecureStorageService(_MemoryStorage()),
      enableLogging: false,
    );
    dio.httpClientAdapter = adapter;
    return DioSyncTransport(dio: dio, endpoint: '/push');
  }

  test('8. sends Idempotency-Key + X-Company-ID, parses server data', () async {
    final row = await svc.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{"id":"q1"}',
    );
    final adapter = CapturingAdapter(
      200,
      '{"server_id":"s9","server_updated_at":4242}',
    );

    final outcome = await transportFor(adapter).push(row);

    expect(outcome, isA<PushSuccess>());
    final ok = outcome as PushSuccess;
    expect(ok.serverId, 's9');
    expect(ok.serverUpdatedAt, 4242);
    expect(adapter.seen!.headers['Idempotency-Key'], row.idempotencyKey);
    expect(adapter.seen!.headers['X-Company-ID'], 'supplies');
    expect(adapter.seen!.method, 'POST');
  });

  test('network/5xx/408/429 are retryable', () async {
    final row = await svc.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    for (final status in [500, 503, 408, 429]) {
      final outcome = await transportFor(CapturingAdapter(status)).push(row);
      expect(outcome, isA<PushFailure>(), reason: 'HTTP $status');
      expect(
        (outcome as PushFailure).retryable,
        isTrue,
        reason: 'HTTP $status',
      );
    }
  });

  test('other 4xx are final', () async {
    final row = await svc.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    for (final status in [400, 401, 403, 404, 422]) {
      final outcome = await transportFor(CapturingAdapter(status)).push(row);
      expect(outcome, isA<PushFailure>(), reason: 'HTTP $status');
      final failure = outcome as PushFailure;
      expect(failure.retryable, isFalse, reason: 'HTTP $status');
      expect(failure.message, contains('HTTP $status'));
    }
  });

  test('malformed bodies are final, without burning attempts', () async {
    final row = await svc.enqueue(
      entityType: 'quote',
      entityId: 'q1',
      operation: SyncOperation.create,
      payloadJson: '{}',
    );
    // 2xx without server_id mapping = contract bug, not transient.
    final bad200 = await transportFor(
      CapturingAdapter(200, '{"x":1}'),
    ).push(row);
    expect((bad200 as PushFailure).retryable, isFalse);

    // Unparseable local payload never even hits the adapter.
    final badLocal = await svc.enqueue(
      entityType: 'quote',
      entityId: 'q2',
      operation: SyncOperation.create,
      payloadJson: 'not-json',
    );
    final adapter = CapturingAdapter(
      200,
      '{"server_id":"s","server_updated_at":1}',
    );
    final outcome = await transportFor(adapter).push(badLocal);
    expect((outcome as PushFailure).retryable, isFalse);
    expect(adapter.seen, isNull);
  });

  // TASK 31: real batch wire impl — wire shape, per-row classification,
  // batch-level statuses, never-throw guarantees.
  group('pushBatch wire (TASK 31)', batchSection);
}

// ── pushBatch wire tests (TASK 31) ─────────────────────────────────────────

/// Answers from a script of steps; records every outgoing request. The last
/// step repeats when the script is exhausted (burst-style tests just supply
/// one step). A step is either an HTTP status (answered with the paired
/// body) or a [DioException] to rethrow (network-level failures).
class ScriptedAdapter implements HttpClientAdapter {
  final List<Object> steps; // int status | DioException
  final List<String> bodies;
  final List<RequestOptions> seen = [];
  int calls = 0;

  ScriptedAdapter(Object step, [String body = '{}'])
    : steps = [step],
      bodies = [body];
  ScriptedAdapter.scripted(this.steps, this.bodies);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    final i = calls < steps.length ? calls : steps.length - 1;
    calls++;
    final step = steps[i];
    if (step is DioException) throw step;
    return ResponseBody.fromString(bodies[i], step as int);
  }

  @override
  void close({bool force = false}) {}
}

Object decodedBody(RequestOptions o) {
  final d = o.data;
  return d is String ? jsonDecode(d) as Object : d as Object;
}

void batchSection() {
  late SyncDb db;
  late OutboxService svc;

  setUp(() {
    db = SyncDb(NativeDatabase.memory());
    svc = OutboxService(db: db, company: CompanyConfig('supplies'));
  });

  tearDown(() => db.close());

  DioSyncTransport transportFor(ScriptedAdapter adapter) {
    final dio = DioFactory.create(
      company: CompanyConfig('supplies'),
      secureStorage: SecureStorageService(_MemoryStorage()),
      enableLogging: false,
    );
    dio.httpClientAdapter = adapter;
    return DioSyncTransport(dio: dio, endpoint: '/push_outbox_batch');
  }

  Future<List<SyncOutboxData>> seedRows(int n) async {
    final rows = <SyncOutboxData>[];
    for (var i = 1; i <= n; i++) {
      rows.add(
        await svc.enqueue(
          entityType: 'quote',
          entityId: 'q$i',
          operation: SyncOperation.create,
          payloadJson: '{"type":"create_quote","quote_id":"q$i","total":$i}',
        ),
      );
    }
    return rows;
  }

  Map<String, Object?> okVerdict(String key, String sid, int ts) => {
    'key': key,
    'ok': true,
    'server_id': sid,
    'server_updated_at': ts,
    'error': null,
    'retryable': false,
  };

  test('wire shape: ONE POST, [{key,payload}...] in request order; '
      'shuffled server order still acks by key', () async {
    final rows = await seedRows(3);
    final adapter = ScriptedAdapter(
      200,
      jsonEncode([
        okVerdict(rows[2].idempotencyKey, 's3', 3), // server answered shuffled
        okVerdict(rows[0].idempotencyKey, 's1', 1),
        okVerdict(rows[1].idempotencyKey, 's2', 2),
      ]),
    );

    final outcome = await transportFor(adapter).pushBatch(rows);

    expect(outcome.status, BatchPushStatus.ok);
    expect(adapter.seen, hasLength(1), reason: 'one chunk = one request');
    expect(adapter.seen.single.method, 'POST');

    // Wire body: a JSON ARRAY of {key, payload} with DECODED payloads,
    // in request order, keys verbatim from the outbox rows.
    final body = decodedBody(adapter.seen.single);
    expect(body, isA<List<dynamic>>());
    final list = body as List<Object?>;
    expect(list, hasLength(3));
    for (var i = 0; i < 3; i++) {
      expect(
        (list[i] as Map)['key'],
        rows[i].idempotencyKey,
        reason: 'request order, key per row',
      );
      expect(
        (list[i] as Map)['payload'],
        jsonDecode(rows[i].payloadJson) as Object,
        reason: 'payload_json decoded before sending',
      );
    }

    // Correlation BY KEY (response was shuffled) — verdicts assembled in
    // request order with the right server mapping.
    final v = outcome.rows;
    expect(v, hasLength(3));
    expect(v[0].idempotencyKey, rows[0].idempotencyKey);
    expect(v[0].ok, isTrue);
    expect(v[0].serverId, 's1');
    expect(v[0].serverUpdatedAt, 1);
    expect(v[1].serverId, 's2');
    expect(v[2].serverId, 's3');
  });

  test(
    'per-row classification mirrors the v11 final/retryable classes',
    () async {
      final rows = await seedRows(10);
      final body = jsonEncode([
        {
          'key': rows[0].idempotencyKey,
          'ok': false,
          'error': 'invalid_lines',
          'retryable': false,
        },
        {
          'key': rows[1].idempotencyKey,
          'ok': false,
          'error': 'unknown_product:9',
          'retryable': false,
        },
        {
          'key': rows[2].idempotencyKey,
          'ok': false,
          'error': 'company_mismatch',
          'retryable': false,
        },
        {
          'key': rows[3].idempotencyKey,
          'ok': false,
          'error': 'not_a_member',
          'retryable': false,
        },
        {
          'key': rows[4].idempotencyKey,
          'ok': false,
          'error': 'missing_key',
          'retryable': false,
        },
        // SHOP-CLOSE-LOOP (v14): coupon + delivery verdicts — the echoed
        // code form and the bare/malformed form are BOTH final.
        {
          'key': rows[5].idempotencyKey,
          'ok': false,
          'error': 'invalid_coupon:NOPE',
          'retryable': false,
        },
        {
          'key': rows[6].idempotencyKey,
          'ok': false,
          'error': 'invalid_coupon',
          'retryable': false,
        },
        {
          'key': rows[7].idempotencyKey,
          'ok': false,
          'error': 'invalid_delivery',
          'retryable': false,
        },
        {
          'key': rows[8].idempotencyKey,
          'ok': false,
          'error': 'missing_row_verdict',
          'retryable': true,
        },
        {
          'key': rows[9].idempotencyKey,
          'ok': false,
          'error': 'something_unexpected',
          'retryable': true,
        },
      ]);
      final outcome = await transportFor(
        ScriptedAdapter(200, body),
      ).pushBatch(rows);

      expect(outcome.status, BatchPushStatus.ok);
      final v = outcome.rows;
      expect(v[0].error, 'invalid_lines');
      expect(v[0].retryable, isFalse, reason: 'validation verdict = final');
      for (final i in [1, 2, 3, 4]) {
        expect(v[i].retryable, isFalse, reason: v[i].error!);
      }
      // SHOP-CLOSE-LOOP additions: coupon (echoed + bare) + delivery.
      expect(v[5].error, 'invalid_coupon:NOPE');
      expect(
        v[5].retryable,
        isFalse,
        reason: 'unknown/expired coupon = final, code echoed back',
      );
      expect(v[6].retryable, isFalse, reason: 'malformed coupon = final');
      expect(v[7].retryable, isFalse, reason: 'oversized delivery = final');
      expect(v[8].retryable, isTrue, reason: 'contract gap = retry');
      expect(
        v[9].retryable,
        isTrue,
        reason: 'unknown error = retry, never park',
      );
    },
  );

  test('row absent from the response → retryable missing_row_verdict; '
      'ok-claim with unreadable mapping → final', () async {
    final rows = await seedRows(2);
    final body = jsonEncode([
      {
        'key': rows[0].idempotencyKey,
        'ok': true,
      }, // ok claimed, mapping missing
      okVerdict(rows[1].idempotencyKey, 's2', 9),
    ]);
    final outcome = await transportFor(
      ScriptedAdapter(200, body),
    ).pushBatch(rows);

    final v = outcome.rows;
    expect(v[0].ok, isFalse);
    expect(v[0].error, 'bad ok verdict shape');
    expect(
      v[0].retryable,
      isFalse,
      reason: 'contract bug, mirrors legacy bad success payload',
    );
    expect(v[1].serverId, 's2');

    final absent = await transportFor(
      ScriptedAdapter(200, jsonEncode([])),
    ).pushBatch(rows);
    expect(absent.status, BatchPushStatus.ok);
    for (final r in absent.rows) {
      expect(r.ok, isFalse);
      expect(r.error, 'missing_row_verdict');
      expect(
        r.retryable,
        isTrue,
        reason: 'resending dedups — never silently ack',
      );
    }
  });

  test(
    'batch-level statuses: 408/429/5xx → retryable; 400/422 → rejected',
    () async {
      final rows = await seedRows(2);
      for (final status in [408, 429, 500, 503]) {
        final outcome = await transportFor(
          ScriptedAdapter(status),
        ).pushBatch(rows);
        expect(
          outcome.status,
          BatchPushStatus.retryable,
          reason: 'HTTP $status',
        );
        expect(outcome.message, contains('HTTP $status'));
      }
      for (final status in [400, 422]) {
        final outcome = await transportFor(
          ScriptedAdapter(status),
        ).pushBatch(rows);
        expect(
          outcome.status,
          BatchPushStatus.rejected,
          reason: 'HTTP $status',
        );
      }
    },
  );

  test('batch-level network error → retryable', () async {
    final rows = await seedRows(2);
    // A plain exception from the socket layer: dio wraps it into a
    // DioException (type=unknown, no HTTP status) — the transport must
    // classify it retryable and never throw.
    final network = await transportFor(
      ScriptedAdapter(StateError('connection reset mid-request')),
    ).pushBatch(rows);
    expect(network.status, BatchPushStatus.retryable);
  });

  test('bad payload_json: own FINAL verdict, siblings still sent; '
      'all-bad → no request at all', () async {
    final rows = await seedRows(2);
    final bad = await svc.enqueue(
      entityType: 'quote',
      entityId: 'qBad',
      operation: SyncOperation.create,
      payloadJson: 'not-json',
    );
    final adapter = ScriptedAdapter(
      200,
      jsonEncode([okVerdict(rows[0].idempotencyKey, 's1', 1)]),
    );

    final outcome = await transportFor(
      adapter,
    ).pushBatch([rows[0], bad, rows[1]]);

    expect(outcome.status, BatchPushStatus.ok);
    final v = {for (final r in outcome.rows) r.idempotencyKey: r};
    expect(v[bad.idempotencyKey]!.ok, isFalse);
    expect(v[bad.idempotencyKey]!.error, contains('bad payload_json'));
    expect(v[bad.idempotencyKey]!.retryable, isFalse);
    expect(v[rows[0].idempotencyKey]!.ok, isTrue);
    expect(
      v[rows[1].idempotencyKey]!.ok,
      isFalse,
      reason: 'not submitted, not answered',
    );
    expect(v[rows[1].idempotencyKey]!.retryable, isTrue);
    // Wire body carried only the decodable rows (2 of 3).
    expect(decodedBody(adapter.seen.single) as List<Object?>, hasLength(2));

    final adapter2 = ScriptedAdapter(200, '[]');
    final allBad = await transportFor(adapter2).pushBatch([bad]);
    expect(allBad.status, BatchPushStatus.ok);
    expect(allBad.rows.single.error, contains('bad payload_json'));
    expect(adapter2.seen, isEmpty, reason: 'nothing sendable — no request');
  });

  test('2xx with a non-array or unparseable body', () async {
    final rows = await seedRows(1);
    // Definitive wrong shape (valid JSON, not an array) = contract bug →
    // rejected (TASK 28 enum doc: retrying can never fix the shape).
    final wrongShape = await transportFor(
      ScriptedAdapter(200, '{"error":"x"}'),
    ).pushBatch(rows);
    expect(wrongShape.status, BatchPushStatus.rejected);

    // Unparseable body is AMBIGUOUS (truncated response vs contract bug) —
    // the safe verdict is retryable: resends dedup per row.
    final unparseable = await transportFor(
      ScriptedAdapter(200, '<html>oops'),
    ).pushBatch(rows);
    expect(unparseable.status, BatchPushStatus.retryable);
    expect(unparseable.message, contains('bad batch envelope'));
  });

  test('empty chunk answers ok([]) without a request', () async {
    final adapter = ScriptedAdapter(200, '[]');
    final outcome = await transportFor(adapter).pushBatch(const []);
    expect(outcome.status, BatchPushStatus.ok);
    expect(outcome.rows, isEmpty);
    expect(adapter.seen, isEmpty);
  });
}

// Minimal in-memory storage so DioFactory can build (auth header not asserted here).
class _MemoryStorage extends FlutterSecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => null;

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}
}
