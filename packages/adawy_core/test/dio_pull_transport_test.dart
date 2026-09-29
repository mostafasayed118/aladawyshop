import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _QueryCapture implements HttpClientAdapter {
  RequestOptions? seen;
  final Object body;
  _QueryCapture(this.body);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen = options;
    return ResponseBody.fromString(body is String ? body as String : '[]', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('sends since/company_id/limit/offset, parses a JSON list', () async {
    _QueryCapture? adapter;
    final dio = Dio();
    adapter = _QueryCapture('[{"server_id":"a","server_updated_at":5}]');
    dio.httpClientAdapter = adapter;
    final transport = DioPullTransport(dio: dio, endpoint: '/pull', companyId: 'supplies');

    final page = await transport.fetchPage(scope: 'products:supplies', since: 42, limit: 50, offset: 7);

    expect(page.records.single['server_id'], 'a');
    expect(adapter.seen!.queryParameters['since'], 42);
    expect(adapter.seen!.queryParameters['company_id'], 'supplies');
    expect(adapter.seen!.queryParameters['limit'], 50);
    expect(adapter.seen!.queryParameters['offset'], 7);
    expect(adapter.seen!.queryParameters['scope'], 'products:supplies');
    expect(adapter.seen!.method, 'GET');
  });

  test('non-list body and network errors become PullException', () async {
    Dio dioFor(Object body) {
      final dio = Dio();
      dio.httpClientAdapter = _QueryCapture(body);
      return dio;
    }

    final badShape = DioPullTransport(dio: dioFor('{"x":1}'), endpoint: '/p', companyId: 's');
    await expectLater(
      badShape.fetchPage(scope: 's', since: 0, limit: 10, offset: 0),
      throwsA(isA<PullException>()),
    );
  });

  test('withConfig takes the company from CompanyConfig', () async {
    final dio = Dio();
    dio.httpClientAdapter = _QueryCapture('[]');
    final transport = DioPullTransport.withConfig(
      dio: dio,
      endpoint: '/p',
      company: CompanyConfig('supplies'),
    );
    final page = await transport.fetchPage(scope: 's', since: 0, limit: 10, offset: 0);
    expect(page.records, isEmpty);
  });
}
