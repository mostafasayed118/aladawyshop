import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/sync/services/quotes_pull_transport.dart';

/// S-FIX-8 (shop bug-hunt SYNC wave): a malformed pull entry must be LOUD
/// never cursor-skipped. A row the transport used to skip (non-object) or
/// add keyless (missing id/updated_at) now throws PullException: no cursor
/// advance, the engine retries loudly. Well-formed pages stay byte-identical.
/// Additive file  frozen tests untouched.
void main() {
  DioQuotesPullTransport transportOf(Object? body, {String? contentType}) {
    final dio = Dio(BaseOptions(baseUrl: 'https://x.test'))
      ..httpClientAdapter = _FakeRestAdapter(body, contentType: contentType);
    return DioQuotesPullTransport(
      dio: dio,
      endpoint: '/rest/v1/quotes',
      companyId: 'supplies',
    );
  }

  test('a non-object row throws PullException (never skipped)', () async {
    final t = transportOf([
      {'id': 'srv-ok', 'updated_at': 100},
      'not-a-map',
    ]);
    await expectLater(
      t.fetchPage(scope: 'quotes', since: 0, limit: 10, offset: 0),
      throwsA(
        isA<PullException>().having(
          (e) => e.message,
          'message',
          'malformed record: expected an object',
        ),
      ),
    );
  });

  test(
    'a row without an id throws PullException (never added keyless)',
    () async {
      final t = transportOf([
        {'updated_at': 100, 'status': 'sent'},
      ]);
      await expectLater(
        t.fetchPage(scope: 'quotes', since: 0, limit: 10, offset: 0),
        throwsA(
          isA<PullException>().having(
            (e) => e.message,
            'message',
            'malformed record: missing id/updated_at cursor keys',
          ),
        ),
      );
    },
  );

  test('a row without updated_at throws PullException', () async {
    final t = transportOf([
      {'id': 'srv-x', 'status': 'sent'},
    ]);
    await expectLater(
      t.fetchPage(scope: 'quotes', since: 0, limit: 10, offset: 0),
      throwsA(isA<PullException>()),
    );
  });

  test(
    'a well-formed page stays byte-identical (canonical keys mapped)',
    () async {
      final t = transportOf([
        {
          'id': 'srv-1',
          'updated_at': 1234567890123,
          'status': 'sent',
          'total_retail': 10,
          'quote_items': <Object>[],
        },
      ]);
      final page = await t.fetchPage(
        scope: 'quotes',
        since: 0,
        limit: 10,
        offset: 0,
      );
      final r = page.records.single;
      expect(r['server_id'], 'srv-1');
      expect(r['server_updated_at'], 1234567890123);
      expect(r['status'], 'sent');
    },
  );
}

/// In-memory Dio adapter (mirror of the quotes_pull_test one): a non-JSON
/// content type leaves `res.data` a raw String for the decode seam.
class _FakeRestAdapter implements HttpClientAdapter {
  _FakeRestAdapter(this.body, {String? contentType})
    : contentType = contentType ?? Headers.jsonContentType;

  final Object? body;
  final String contentType;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }
}
