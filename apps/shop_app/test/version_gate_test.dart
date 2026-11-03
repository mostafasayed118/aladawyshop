import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/version/data/min_version_transport.dart';
import 'package:shop_app/features/version/store_launcher.dart';
import 'package:shop_app/features/version/version_gate.dart';

/// TIPS-4: the min-version transport's wire shape + FAIL-OPEN contract, and
/// the gate orchestrator's state machine  real [VersionGate] over faked
/// seams (transport/launcher), no platform channels anywhere.
///
/// Captures the outgoing request, answers with a canned status + body
/// (coupon_catalog_test's StubAdapter precedent).
class StubAdapter implements HttpClientAdapter {
  final int status;
  final String body;
  final Duration? delay;
  RequestOptions? seen;
  StubAdapter(this.status, [this.body = '[]', this.delay]);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen = options;
    final d = delay;
    if (d != null) await Future<void>.delayed(d);
    return ResponseBody.fromString(body, status);
  }

  @override
  void close({bool force = false}) {}
}

class FakeMinVersionTransport implements MinVersionTransport {
  ({String minVersion, bool hard})? row;
  int calls = 0;

  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async {
    calls++;
    return row;
  }
}

class FakeUpdateLauncher implements UpdateLauncher {
  int calls = 0;

  @override
  void openStorePage() => calls++;
}

VersionGate gateFor(FakeMinVersionTransport t, {String local = '1.0.0'}) =>
    VersionGate(
      transport: t,
      launcher: FakeUpdateLauncher(),
      isAndroid: true,
      localVersion: local,
    );

void main() {
  group('DioMinVersionTransport  wire shape + fail-open', () {
    DioMinVersionTransport transportFor(HttpClientAdapter adapter) {
      final dio = Dio();
      dio.httpClientAdapter = adapter;
      return DioMinVersionTransport(
        dio: dio,
        endpoint: '/rest/v1/app_min_versions',
        anonKey: 'anon-test-key',
      );
    }

    test('wire shape: GET + apikey (anon posture, NO Authorization)', () async {
      final adapter = StubAdapter(200, '[]');
      await transportFor(adapter).fetchShopMinVersion();

      final seen = adapter.seen!;
      expect(seen.method, 'GET');
      expect(seen.path, '/rest/v1/app_min_versions');
      expect(seen.queryParameters, {
        'select': 'min_version,hard',
        'app': 'eq.shop',
        'order': 'updated_at.desc',
        'limit': '1',
      });
      expect(seen.headers['apikey'], 'anon-test-key');
      // The table is anon-readable (RLS opens SELECT to anon): no member
      // JWT rides this read  the signed-out/demo gate checks it too.
      expect(seen.headers['Authorization'], isNull);
    });

    test('200 + row maps to the record (hard true and false)', () async {
      final soft = await transportFor(
        StubAdapter(
          200,
          jsonEncode([
            {'app': 'shop', 'min_version': '1.1.0', 'hard': false},
          ]),
        ),
      ).fetchShopMinVersion();
      expect(soft, isNotNull);
      expect(soft!.minVersion, '1.1.0');
      expect(soft.hard, isFalse);

      final hard = await transportFor(
        StubAdapter(
          200,
          jsonEncode([
            {'app': 'shop', 'min_version': '2.0.0', 'hard': true},
          ]),
        ),
      ).fetchShopMinVersion();
      expect(hard!.minVersion, '2.0.0');
      expect(hard.hard, isTrue);
    });

    test('absent row (empty list) -> null (gate INACTIVE)', () async {
      final row = await transportFor(
        StubAdapter(200, '[]'),
      ).fetchShopMinVersion();
      expect(row, isNull);
    });

    test(
      'non-200 (404 pre-apply table, 401, 500) -> null, never throws',
      () async {
        for (final status in [404, 401, 500]) {
          final row = await transportFor(
            StubAdapter(
              status,
              '{"code":"PGRST205","message":"missing table"}',
            ),
          ).fetchShopMinVersion();
          expect(row, isNull, reason: 'HTTP $status');
        }
      },
    );

    test(
      'malformed bodies (non-list, non-map row, bad fields) -> null',
      () async {
        final t = transportFor(StubAdapter(200, '{"x":1}'));
        expect(await t.fetchShopMinVersion(), isNull);
        expect(
          await transportFor(
            StubAdapter(200, jsonEncode(['not-a-map'])),
          ).fetchShopMinVersion(),
          isNull,
        );
        expect(
          await transportFor(
            StubAdapter(
              200,
              jsonEncode([
                {'min_version': 5, 'hard': true},
              ]),
            ),
          ).fetchShopMinVersion(),
          isNull,
        );
        expect(
          await transportFor(
            StubAdapter(
              200,
              jsonEncode([
                {'min_version': '', 'hard': true},
              ]),
            ),
          ).fetchShopMinVersion(),
          isNull,
        );
        expect(
          await transportFor(
            StubAdapter(200, 'not-json-at-all'),
          ).fetchShopMinVersion(),
          isNull,
        );
      },
    );

    test('connection failure -> null (fail-open)', () async {
      final dio = Dio();
      dio.httpClientAdapter = _ThrowingAdapter();
      final t = DioMinVersionTransport(
        dio: dio,
        endpoint: '/rest/v1/app_min_versions',
        anonKey: 'anon-test-key',
      );
      expect(await t.fetchShopMinVersion(), isNull);
    });

    test('timeout 8s: the configured total cap -> null (fail-open)', () async {
      final dio = Dio();
      dio.httpClientAdapter = StubAdapter(
        200,
        jsonEncode([
          {'min_version': '9.9.9', 'hard': true},
        ]),
        const Duration(milliseconds: 400),
      );
      final t = DioMinVersionTransport(
        dio: dio,
        endpoint: '/rest/v1/app_min_versions',
        anonKey: 'anon-test-key',
        timeout: const Duration(milliseconds: 50), // test seam
      );
      expect(await t.fetchShopMinVersion(), isNull);
    });

    test('production default timeout is the brief 8s', () {
      final dio = Dio();
      dio.httpClientAdapter = StubAdapter(200, '[]');
      final t = DioMinVersionTransport(
        dio: dio,
        endpoint: '/rest/v1/app_min_versions',
        anonKey: 'anon-test-key',
      );
      expect(t.timeout, const Duration(seconds: 8));
    });
  });

  group('VersionGate  state machine', () {
    test('null row (any failure) -> stays idle  FAIL-OPEN', () async {
      final t = FakeMinVersionTransport();
      final gate = gateFor(t);
      await gate.load();
      expect(gate.state.value, VersionGateState.idle);
      gate.dispose();
    });

    test('local >= min (equal and newer) -> idle', () async {
      final equal = FakeMinVersionTransport()
        ..row = (minVersion: '1.0.0', hard: false);
      final gate = gateFor(equal);
      await gate.load();
      expect(gate.state.value, VersionGateState.idle);
      gate.dispose();

      final newer = FakeMinVersionTransport()
        ..row = (minVersion: '1.0.0', hard: true);
      final gate2 = gateFor(newer, local: '2.3.4');
      await gate2.load();
      expect(gate2.state.value, VersionGateState.idle);
      gate2.dispose();
    });

    test('local < min: hard=false -> soft, hard=true -> hard', () async {
      final soft = FakeMinVersionTransport()
        ..row = (minVersion: '1.1.0', hard: false);
      final gate = gateFor(soft);
      await gate.load();
      expect(gate.state.value, VersionGateState.soft);
      gate.dispose();

      final hard = FakeMinVersionTransport()
        ..row = (minVersion: '1.1.0', hard: true);
      final gate2 = gateFor(hard);
      await gate2.load();
      expect(gate2.state.value, VersionGateState.hard);
      gate2.dispose();
    });

    test(
      'unparsable local version reads as 0.0.0 -> outdated (disclosed)',
      () async {
        final t = FakeMinVersionTransport()
          ..row = (minVersion: '0.0.1', hard: false);
        final gate = gateFor(t, local: 'not-a-version');
        await gate.load();
        expect(gate.state.value, VersionGateState.soft);
        gate.dispose();
      },
    );

    test(
      'load() is single-shot: once per app start, remounts are no-ops',
      () async {
        final t = FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false);
        final gate = gateFor(t);
        await gate.load();
        await gate.load();
        await gate.load();
        expect(t.calls, 1);
        gate.dispose();
      },
    );

    test(
      'off-Android: hard row does NOT emit (suppressed off Android)',
      () async {
        final t = FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: true);
        final gate = VersionGate(
          transport: t,
          launcher: FakeUpdateLauncher(),
          isAndroid: false,
        );
        await gate.load();
        expect(gate.state.value, VersionGateState.idle);
        gate.dispose();
      },
    );

    test(
      'dismissSoft: soft -> idle; hard NEVER dismisses; idle untouched',
      () async {
        final soft = FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false);
        final gate = gateFor(soft);
        await gate.load();
        expect(gate.state.value, VersionGateState.soft);
        gate.dismissSoft();
        expect(gate.state.value, VersionGateState.idle);
        gate.dismissSoft(); // no-op from idle
        expect(gate.state.value, VersionGateState.idle);
        gate.dispose();

        final hard = FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: true);
        final gate2 = gateFor(hard);
        await gate2.load();
        gate2.dismissSoft();
        expect(
          gate2.state.value,
          VersionGateState.hard,
          reason: 'the hard sheet is non-dismissible',
        );
        gate2.dispose();
      },
    );

    test('openStore delegates to the injected launcher (fake; no channel)', () {
      final launcher = FakeUpdateLauncher();
      final gate = VersionGate(
        transport: FakeMinVersionTransport(),
        launcher: launcher,
        isAndroid: true,
      );
      expect(launcher.calls, 0);
      gate.openStore();
      expect(launcher.calls, 1);
      gate.dispose();
    });
  });
}

class _ThrowingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => throw DioException.connectionError(
    reason: 'offline',
    requestOptions: options,
  );

  @override
  void close({bool force = false}) {}
}
