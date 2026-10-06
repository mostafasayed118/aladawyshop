import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/quote/services/coupon_catalog.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';

/// SHOP-CLOSE-LOOP: the server coupon catalog seam — wire shape, row
/// mapping, and the SILENT-EMPTY contract (any failure ⇒ empty list, never
/// throws, no request after a missing token).
/// Captures the outgoing request, answers with a canned status + body.
class StubAdapter implements HttpClientAdapter {
  final int status;
  final String body;
  RequestOptions? seen;
  StubAdapter(this.status, [this.body = '[]']);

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

class ThrowingAdapter implements HttpClientAdapter {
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

void main() {
  DioCouponCatalog catalogFor(
    HttpClientAdapter adapter, {
    Future<String?> Function()? resolveToken,
  }) {
    final dio = Dio();
    dio.httpClientAdapter = adapter;
    return DioCouponCatalog(
      dio: dio,
      endpoint: '/rest/v1/coupons',
      anonKey: 'anon-test-key',
      resolveToken: resolveToken ?? (() async => 'jwt-member'),
      companyId: 'supplies',
    );
  }

  test(
    'wire shape: GET with member JWT + apikey + the three filters',
    () async {
      final adapter = StubAdapter(200, '[]');
      await catalogFor(adapter).fetch();

      final seen = adapter.seen!;
      expect(seen.method, 'GET');
      expect(seen.path, '/rest/v1/coupons');
      expect(seen.queryParameters, {
        'company_id': 'eq.supplies',
        'deleted_at': 'is.null',
        'select': 'code,amount,expires_at',
      });
      expect(seen.headers['Authorization'], 'Bearer jwt-member');
      expect(seen.headers['apikey'], 'anon-test-key');
    },
  );

  test('rows map to amount-only (fixed) definitions; expiry parsed', () async {
    final adapter = StubAdapter(
      200,
      jsonEncode([
        {'code': 'SAVE25', 'amount': 25, 'expires_at': null},
        {
          'code': 'RAMADAN50',
          'amount': 50.5,
          'expires_at': '2027-08-20T23:59:59+00:00',
        },
      ]),
    );
    final coupons = await catalogFor(adapter).fetch();

    expect(coupons, hasLength(2));
    expect(coupons[0].code, 'SAVE25');
    expect(coupons[0].kind, CouponKind.fixed);
    expect(coupons[0].value, 25.0);
    expect(coupons[0].validUntil, isNull);
    expect(coupons[1].value, 50.5);
    expect(coupons[1].validUntil, DateTime.utc(2027, 8, 20, 23, 59, 59));
  });

  test('malformed rows are skipped, valid siblings kept', () async {
    final adapter = StubAdapter(
      200,
      jsonEncode([
        {'code': '', 'amount': 10, 'expires_at': null}, // empty code
        {'code': 'NO_AMOUNT'}, // missing amount
        {'code': 'STR_AMOUNT', 'amount': '25'}, // amount not numeric
        {'code': 'OK1', 'amount': 12, 'expires_at': null},
      ]),
    );
    final coupons = await catalogFor(adapter).fetch();
    expect(coupons.map((c) => c.code), ['OK1']);
  });

  test('no member JWT ⇒ empty catalog, NO request', () async {
    final adapter = StubAdapter(200, '[]');
    final coupons = await catalogFor(
      adapter,
      resolveToken: () async => null,
    ).fetch();
    expect(coupons, isEmpty);
    expect(adapter.seen, isNull, reason: 'demo/offline gate never dials');
  });

  test(
    'silent-empty on HTTP errors, network failure, and a bad body',
    () async {
      for (final status in [401, 404, 500]) {
        final coupons = await catalogFor(
          StubAdapter(status, '{"x":1}'),
        ).fetch();
        expect(coupons, isEmpty, reason: 'HTTP $status');
      }
      expect(
        await catalogFor(ThrowingAdapter()).fetch(),
        isEmpty,
        reason: 'offline',
      );
      // Non-list body (contract drift) degrades to empty too.
      expect(await catalogFor(StubAdapter(200, '{"x":1}')).fetch(), isEmpty);
    },
  );
}
