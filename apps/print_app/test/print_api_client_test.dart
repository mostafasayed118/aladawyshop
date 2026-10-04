import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:print_app/features/builder/data/print_api_client.dart';
import 'package:print_app/features/builder/data/print_quote_repository.dart';
import 'package:print_app/shared/domain/print_models.dart';
import 'package:print_app/shared/domain/print_quote_payload.dart';
import 'test_supabase_config.dart';

const _spec = PrintQuoteSpec(
  fromProduct: 'business-cards',
  paper: 'coated',
  size: 'a4',
  customSizeText: '',
  finish: 'matte',
  quantity: '500',
  firstName: 'أحمد',
  lastName: 'سيد',
  company: '',
  email: 'a@b.com',
  phone: '123456',
  notes: 'ملاحظات',
);

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.functions/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

void main() {
  group('PrintApiClient', () {
    test('returns the reference on 201', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(201, {'reference': 'PT-2026-1'}),
        data: Matchers.any,
      );
      final client = PrintApiClient(dio: dio, config: testSupabase);
      expect(await client.submitQuote({'first_name': 'أحمد'}), 'PT-2026-1');
    });

    test('422 validation error throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(422, {'error': 'missing_name'}),
        data: Matchers.any,
      );
      final client = PrintApiClient(dio: dio, config: testSupabase);
      expect(() => client.submitQuote(const {}), throwsA(isA<DioException>()));
    });

    test('server 500 throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(500, {'error': 'insert_failed'}),
        data: Matchers.any,
      );
      final client = PrintApiClient(dio: dio, config: testSupabase);
      expect(() => client.submitQuote(const {}), throwsA(isA<DioException>()));
    });

    test('201 without a reference throws FormatException', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(201, {'foo': 1}),
        data: Matchers.any,
      );
      final client = PrintApiClient(dio: dio, config: testSupabase);
      expect(
        () => client.submitQuote(const {}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('RemotePrintQuoteRepository', () {
    test('success maps to PrintQuoteSuccess with the reference', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(201, {'reference': 'PT-2026-7'}),
        data: Matchers.any,
      );
      final repo = RemotePrintQuoteRepository(
        PrintApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitQuote(_spec);
      expect(result, isA<PrintQuoteSuccess>());
      expect((result as PrintQuoteSuccess).reference, 'PT-2026-7');
    });

    test('500 collapses to PrintQuoteFailure with the server code', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(500, {'error': 'insert_failed'}),
        data: Matchers.any,
      );
      final repo = RemotePrintQuoteRepository(
        PrintApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitQuote(_spec);
      expect(result, isA<PrintQuoteFailure>());
      final failure = result as PrintQuoteFailure;
      // CQ-07: generic message only — backend internals never leak out.
      expect(failure.detail, isNot(contains('insert_failed')));
      expect(failure.detail, isNotEmpty);
      expect(failure.code, EdgeSubmitErrorCode.server);
    });

    test('422 maps to the rejected code', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(422, {'error': 'missing_name'}),
        data: Matchers.any,
      );
      final repo = RemotePrintQuoteRepository(
        PrintApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitQuote(_spec);
      expect(
        (result as PrintQuoteFailure).code,
        EdgeSubmitErrorCode.rejected,
      );
    });

    test('429 maps to the rateLimited code', () async {
      final (dio, adapter) = _mockedHttp();
      // NOTE: no custom headers on this reply — http_mock_adapter delivers
      // a header-carrying 429 as a response-less `unknown` DioException
      // (adapter quirk), which would test the network branch instead.
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(429, {'error': 'rate_limited'}),
        data: Matchers.any,
      );
      final repo = RemotePrintQuoteRepository(
        PrintApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitQuote(_spec);
      expect(
        (result as PrintQuoteFailure).code,
        EdgeSubmitErrorCode.rateLimited,
      );
    });

    test('payload is the exact snake_case contract (v1)', () async {
      final (dio, adapter) = _mockedHttp();
      // Exact-match the request body: if PrintQuotePayload.of drifts from
      // the Edge Function contract (Wave C TS twin), the adapter 404s and
      // this fails — the three-places rule fires loudly.
      adapter.onPost(
        '/print-quote',
        (server) => server.reply(201, {'reference': 'PT-2026-1'}),
        data: {
          'from_product': 'business-cards',
          'paper': 'coated',
          'size': 'a4',
          'custom_size': '',
          'finish': 'matte',
          'quantity': '500',
          'first_name': 'أحمد',
          'last_name': 'سيد',
          'company': '',
          'email': 'a@b.com',
          'phone': '123456',
          'notes': 'ملاحظات',
        },
      );
      final repo = RemotePrintQuoteRepository(
        PrintApiClient(dio: dio, config: testSupabase),
      );
      expect(await repo.submitQuote(_spec), isA<PrintQuoteSuccess>());
    });
  });

  test('payload key-set matches the print-quote Edge Function contract', () {
    // Cross-language lock (three-places rule, contract v1): this hardcoded
    // list mirrors the insert fields the `print-quote` function will read —
    // update BOTH sides together, never one.
    const contract = {
      'from_product',
      'paper',
      'size',
      'custom_size',
      'finish',
      'quantity',
      'first_name',
      'last_name',
      'company',
      'email',
      'phone',
      'notes',
    };
    final keys = PrintQuotePayload.of(_spec).keys.toSet();
    expect(keys, contract);
    // Server-side `website` honeypot rejects any submission carrying it —
    // the client must NEVER send it.
    expect(keys, isNot(contains('website')));
  });
}
