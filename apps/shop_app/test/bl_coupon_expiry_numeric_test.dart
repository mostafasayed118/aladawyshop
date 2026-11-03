import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/quote/services/coupon_catalog.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';

/// BL-WAVE F4 pin (additive): `expires_at` BIGINT epoch-ms parses;
/// legacy ISO strings + null still behave.
class _Stub implements HttpClientAdapter {
  final String body;
  RequestOptions? seen;
  _Stub(this.body);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen = options;
    return ResponseBody.fromString(body, 200);
  }

  @override
  void close({bool force = false}) {}
}

DioCouponCatalog _catalog(_Stub stub) {
  final dio = Dio();
  dio.httpClientAdapter = stub;
  return DioCouponCatalog(
    dio: dio,
    endpoint: '/rest/v1/coupons',
    anonKey: 'anon-test-key',
    resolveToken: () async => 'jwt-member',
    companyId: 'supplies',
  );
}

void main() {
  test(
    'BL-WAVE F4: numeric epoch-ms expiry parses; string + null intact',
    () async {
      final epochMs = DateTime.utc(
        2027,
        8,
        20,
        23,
        59,
        59,
      ).millisecondsSinceEpoch;
      final stub = _Stub(
        jsonEncode([
          {'code': 'NUM1', 'amount': 25, 'expires_at': epochMs},
          {
            'code': 'ISO1',
            'amount': 10,
            'expires_at': '2027-08-20T23:59:59+00:00',
          },
          {'code': 'NOEXP', 'amount': 5, 'expires_at': null},
        ]),
      );
      final coupons = await _catalog(stub).fetch();
      expect(coupons, hasLength(3));
      expect(coupons[0].code, 'NUM1');
      expect(
        coupons[0].validUntil,
        DateTime.fromMillisecondsSinceEpoch(epochMs),
      );
      expect(coupons[0].kind, CouponKind.fixed);
      expect(coupons[1].validUntil, DateTime.utc(2027, 8, 20, 23, 59, 59));
      expect(coupons[2].validUntil, isNull);
    },
  );
}
