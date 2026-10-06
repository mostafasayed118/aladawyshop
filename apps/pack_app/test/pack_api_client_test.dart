import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:pack_app/features/builder/data/pack_api_client.dart';
import 'test_supabase_config.dart';
import 'package:pack_app/features/builder/data/pack_repository.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:pack_app/shared/domain/pack_models.dart';

const _spec = BuildSpec(
  product: 'flexible-rolls',
  layers: '2',
  shape: 'stand-up',
  size: '250g',
  materialFamily: 'foil-barrier',
  finish: 'matte',
  extras: ['zipper'],
  quantity: '10000',
  firstName: 'أحمد',
  lastName: 'سيد',
  company: '',
  country: 'مصر',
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
  group('PackApiClient', () {
    test('returns the reference on 201', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(201, {'reference': 'PK-2026-1'}),
        data: Matchers.any,
      );
      final client = PackApiClient(dio: dio, config: testSupabase);
      expect(await client.submitQuote({'first_name': 'أحمد'}), 'PK-2026-1');
    });

    test('422 validation error throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(422, {'error': 'missing_name'}),
        data: Matchers.any,
      );
      final client = PackApiClient(dio: dio, config: testSupabase);
      expect(() => client.submitQuote(const {}), throwsA(isA<DioException>()));
    });

    test('server 500 throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(500, {'error': 'insert_failed'}),
        data: Matchers.any,
      );
      final client = PackApiClient(dio: dio, config: testSupabase);
      expect(() => client.submitQuote(const {}), throwsA(isA<DioException>()));
    });

    test('201 without a reference throws FormatException', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(201, {'foo': 1}),
        data: Matchers.any,
      );
      final client = PackApiClient(dio: dio, config: testSupabase);
      expect(
        () => client.submitQuote(const {}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('RemotePackRepository', () {
    test('success maps to QuoteSuccess with the reference', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(201, {'reference': 'PK-2026-7'}),
        data: Matchers.any,
      );
      final repo = RemotePackRepository(
        PackApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitQuote(_spec);
      expect(result, isA<QuoteSuccess>());
      expect((result as QuoteSuccess).reference, 'PK-2026-7');
    });

    test('any client throw collapses to QuoteFailure', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(500, {'error': 'insert_failed'}),
        data: Matchers.any,
      );
      final repo = RemotePackRepository(
        PackApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitQuote(_spec);
      expect(result, isA<QuoteFailure>());
      // CQ-07: generic message only — backend internals never leak out.
      final detail = (result as QuoteFailure).detail ?? '';
      expect(detail, isNot(contains('insert_failed')));
      expect(detail, isNotEmpty);
    });

    test('payload is the exact snake_case contract', () async {
      final (dio, adapter) = _mockedHttp();
      // Exact-match the request body: if RemotePackRepository.payload drifts
      // from the Edge Function contract, the adapter 404s and this fails.
      adapter.onPost(
        '/pack-quote',
        (server) => server.reply(201, {'reference': 'PK-2026-1'}),
        data: {
          'product': 'flexible-rolls',
          'layers': '2',
          'shape': 'stand-up',
          'size': '250g',
          'material': 'foil-barrier',
          'finish': 'matte',
          'extras': ['zipper'],
          'quantity': '10000',
          'first_name': 'أحمد',
          'last_name': 'سيد',
          'company': '',
          'country': 'مصر',
          'email': 'a@b.com',
          'phone': '123456',
          'notes': 'ملاحظات',
        },
      );
      final repo = RemotePackRepository(
        PackApiClient(dio: dio, config: testSupabase),
      );
      expect(await repo.submitQuote(_spec), isA<QuoteSuccess>());
    });
  });

  test('SupabaseConfig defaults are configured', () {
    // CORE-HARDEN C1 contract: fromEnvironment is an EMPTY-define passthrough
    // (no committed defaults) — under stock `flutter test` it is NOT
    // configured, resolve() throws (fail-closed), and only an explicitly
    // injected config (testSupabase, as every construction above does) is
    // configured.
    expect(SupabaseConfig.fromEnvironment.isConfigured, isFalse);
    expect(testSupabase.isConfigured, isTrue);
    expect(() => SupabaseConfig.resolve(), throwsStateError);
  });

  test('payload key-set matches the pack-quote Edge Function contract', () {
    // Cross-language lock (reframed 4.6): Dart cannot import the TS
    // function, so this hardcoded list mirrors the insert fields in
    // `supabase/functions/pack-quote/index.ts` (:82-102) — see its NOTE
    // (:17-19). Any added/renamed key on EITHER side must break this
    // test loudly: update both sides together, never one.
    const contract = {
      'product',
      'layers',
      'shape',
      'size',
      'material',
      'finish',
      'extras',
      'quantity',
      'first_name',
      'last_name',
      'company',
      'country',
      'email',
      'phone',
      'notes',
    };
    final keys = RemotePackRepository.payload(_spec).keys.toSet();
    expect(keys, contract);
    // TS-only extra: the `website` honeypot (:54-57) rejects any
    // submission carrying it — the client must NEVER send it.
    expect(keys, isNot(contains('website')));
  });
}
