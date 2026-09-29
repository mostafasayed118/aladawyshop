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
    final adapter = CapturingAdapter(200, '{"server_id":"s9","server_updated_at":4242}');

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
      expect((outcome as PushFailure).retryable, isTrue, reason: 'HTTP $status');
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
    final bad200 = await transportFor(CapturingAdapter(200, '{"x":1}')).push(row);
    expect((bad200 as PushFailure).retryable, isFalse);

    // Unparseable local payload never even hits the adapter.
    final badLocal = await svc.enqueue(
      entityType: 'quote',
      entityId: 'q2',
      operation: SyncOperation.create,
      payloadJson: 'not-json',
    );
    final adapter = CapturingAdapter(200, '{"server_id":"s","server_updated_at":1}');
    final outcome = await transportFor(adapter).push(badLocal);
    expect((outcome as PushFailure).retryable, isFalse);
    expect(adapter.seen, isNull);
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
  }) async =>
      null;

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
