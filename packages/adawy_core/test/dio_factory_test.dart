import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory FlutterSecureStorage — SecureStorageService itself needs a
/// platform channel, so it stays untested; this fake covers the Dio layer.
class MemorySecureStorage extends FlutterSecureStorage {
  final map = <String, String>{};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map[key];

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
  }) async {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }
}

/// Canned HTTP layer: returns [statuses] in call order (last repeats).
class FakeAdapter implements HttpClientAdapter {
  final List<int> statuses;
  int calls = 0;
  final List<RequestOptions> seen = [];

  FakeAdapter(this.statuses);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    final status =
        statuses[calls < statuses.length ? calls : statuses.length - 1];
    calls++;
    return ResponseBody.fromString('{"ok":true}', status);
  }

  @override
  void close({bool force = false}) {}
}

Dio testDio({
  required FakeAdapter adapter,
  required SecureStorageService storage,
  required List<Duration> delays,
}) {
  final dio = DioFactory.create(
    company: CompanyConfig('supplies'),
    secureStorage: storage,
    enableLogging: false,
    retrySleeper: (d) async => delays.add(d),
  );
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  group('DioFactory headers', () {
    test('injects X-Company-ID and Bearer on GET', () async {
      final storage = SecureStorageService(MemorySecureStorage());
      await storage.saveSession('tok123');
      final adapter = FakeAdapter(const [200]);
      final dio = testDio(adapter: adapter, storage: storage, delays: []);

      final res = await dio.get('/ping');

      expect(res.statusCode, 200);
      expect(adapter.calls, 1);
      final headers = adapter.seen.single.headers;
      expect(headers[CompanyConfig.headerName], 'supplies');
      expect(headers['Authorization'], 'Bearer tok123');
    });

    test('omits Authorization when no session, keeps company header', () async {
      final storage = SecureStorageService(MemorySecureStorage());
      final adapter = FakeAdapter(const [200]);
      final dio = testDio(adapter: adapter, storage: storage, delays: []);

      await dio.get('/ping');

      final headers = adapter.seen.single.headers;
      expect(headers[CompanyConfig.headerName], 'supplies');
      expect(headers.containsKey('Authorization'), isFalse);
    });

    test('timeouts match spec (15s / 30s / 30s)', () {
      final dio = DioFactory.create(
        company: CompanyConfig('supplies'),
        secureStorage: SecureStorageService(MemorySecureStorage()),
        enableLogging: false,
      );
      expect(dio.options.connectTimeout, const Duration(seconds: 15));
      expect(dio.options.receiveTimeout, const Duration(seconds: 30));
      expect(dio.options.sendTimeout, const Duration(seconds: 30));
    });
  });

  group('RetryInterceptor (GET/pull only)', () {
    test('retries 5xx with 2s then 8s backoff and succeeds', () async {
      final delays = <Duration>[];
      final adapter = FakeAdapter(const [500, 503, 200]);
      final dio = testDio(
        adapter: adapter,
        storage: SecureStorageService(MemorySecureStorage()),
        delays: delays,
      );

      final res = await dio.get('/catalog');

      expect(res.statusCode, 200);
      expect(adapter.calls, 3);
      expect(delays, const [Duration(seconds: 2), Duration(seconds: 8)]);
    });

    test('gives up after 3 retries (2s, 8s, 30s)', () async {
      final delays = <Duration>[];
      final adapter = FakeAdapter(const [500]);
      final dio = testDio(
        adapter: adapter,
        storage: SecureStorageService(MemorySecureStorage()),
        delays: delays,
      );

      await expectLater(dio.get('/catalog'), throwsA(isA<DioException>()));
      expect(adapter.calls, 4); // 1 initial + 3 retries
      expect(delays, const [
        Duration(seconds: 2),
        Duration(seconds: 8),
        Duration(seconds: 30),
      ]);
    });

    test('retries 429', () async {
      final delays = <Duration>[];
      final adapter = FakeAdapter(const [429, 200]);
      final dio = testDio(
        adapter: adapter,
        storage: SecureStorageService(MemorySecureStorage()),
        delays: delays,
      );

      final res = await dio.get('/catalog');

      expect(res.statusCode, 200);
      expect(adapter.calls, 2);
      expect(delays, const [Duration(seconds: 2)]);
    });

    test('does NOT retry GET on 404', () async {
      final delays = <Duration>[];
      final adapter = FakeAdapter(const [404]);
      final dio = testDio(
        adapter: adapter,
        storage: SecureStorageService(MemorySecureStorage()),
        delays: delays,
      );

      await expectLater(dio.get('/missing'), throwsA(isA<DioException>()));
      expect(adapter.calls, 1);
      expect(delays, isEmpty);
    });

    test('does NOT retry POST on 5xx (outbox owns push)', () async {
      final delays = <Duration>[];
      final adapter = FakeAdapter(const [500, 500]);
      final dio = testDio(
        adapter: adapter,
        storage: SecureStorageService(MemorySecureStorage()),
        delays: delays,
      );

      await expectLater(
        dio.post('/sync', data: {}),
        throwsA(isA<DioException>()),
      );
      expect(adapter.calls, 1);
      expect(delays, isEmpty);
    });
  });
}
