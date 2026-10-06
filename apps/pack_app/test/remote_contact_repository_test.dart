import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/features/contact/data/remote_contact_repository.dart';
import 'test_supabase_config.dart';
import 'package:pack_app/shared/domain/contact_models.dart';

const _message = ContactMessage(
  name: 'أحمد سيد',
  email: 'a@b.com',
  phone: '01012345678',
  message: 'عايز أستفسر عن الأكياس',
);

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.functions/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

void main() {
  group('PackContactApiClient', () {
    test('returns the ref on 200', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(200, {'ref': 'CT-2026-42'}),
        data: Matchers.any,
      );
      final client = PackContactApiClient(dio: dio, config: testSupabase);
      expect(await client.submitContact({'name': 'أحمد'}), 'CT-2026-42');
    });

    test('422 validation error throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(422, {'error': 'missing_name'}),
        data: Matchers.any,
      );
      final client = PackContactApiClient(dio: dio, config: testSupabase);
      expect(
        () => client.submitContact(const {}),
        throwsA(isA<DioException>()),
      );
    });

    test('gateway 401 (missing/invalid JWT) throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(401, {'msg': 'Invalid API key'}),
        data: Matchers.any,
      );
      final client = PackContactApiClient(dio: dio, config: testSupabase);
      expect(
        () => client.submitContact(const {}),
        throwsA(isA<DioException>()),
      );
    });

    test('200 without a ref throws FormatException', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(200, {'foo': 1}),
        data: Matchers.any,
      );
      final client = PackContactApiClient(dio: dio, config: testSupabase);
      expect(
        () => client.submitContact(const {}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('RemoteContactRepository', () {
    test('success maps to ContactSuccess with the ref passthrough', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(200, {'ref': 'CT-2026-7'}),
        data: Matchers.any,
      );
      final repo = RemoteContactRepository(
        PackContactApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitContact(_message);
      expect(result, isA<ContactSuccess>());
      expect((result as ContactSuccess).reference, 'CT-2026-7');
    });

    test('422 missing_name collapses to ContactFailure', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(422, {'error': 'missing_name'}),
        data: Matchers.any,
      );
      final repo = RemoteContactRepository(
        PackContactApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitContact(_message);
      expect(result, isA<ContactFailure>());
    });

    test('422 invalid_email collapses to ContactFailure', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(422, {'error': 'invalid_email'}),
        data: Matchers.any,
      );
      final repo = RemoteContactRepository(
        PackContactApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitContact(_message);
      expect(result, isA<ContactFailure>());
    });

    test('422 invalid_phone collapses to ContactFailure', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(422, {'error': 'invalid_phone'}),
        data: Matchers.any,
      );
      final repo = RemoteContactRepository(
        PackContactApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitContact(_message);
      expect(result, isA<ContactFailure>());
    });

    test('gateway 401 collapses to ContactFailure', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(401, {'msg': 'Invalid API key'}),
        data: Matchers.any,
      );
      final repo = RemoteContactRepository(
        PackContactApiClient(dio: dio, config: testSupabase),
      );
      final result = await repo.submitContact(_message);
      expect(result, isA<ContactFailure>());
      // Same failure shape as the quote flow: generic message only —
      // backend internals never leak out.
      final detail = (result as ContactFailure).detail ?? '';
      expect(detail, isNot(contains('Invalid API key')));
      expect(detail, isNotEmpty);
    });

    test('payload is the exact snake_case contract', () async {
      final (dio, adapter) = _mockedHttp();
      // Exact-match the request body: if RemoteContactRepository.payload
      // drifts from the Edge Function contract, the adapter 404s and this
      // fails.
      adapter.onPost(
        '/pack-contact',
        (server) => server.reply(200, {'ref': 'CT-2026-1'}),
        data: {
          'name': 'أحمد سيد',
          'email': 'a@b.com',
          'phone': '01012345678',
          'message': 'عايز أستفسر عن الأكياس',
        },
      );
      final repo = RemoteContactRepository(
        PackContactApiClient(dio: dio, config: testSupabase),
      );
      expect(await repo.submitContact(_message), isA<ContactSuccess>());
    });
  });

  test('payload key-set matches the pack-contact Edge Function contract', () {
    // Cross-language lock: Dart cannot import the TS function, so this
    // hardcoded list mirrors the validated fields in
    // `supabase/functions/pack-contact/index.ts` (:58-66). Any added/renamed
    // key on EITHER side must break this test loudly: update both sides
    // together, never one.
    const contract = {'name', 'email', 'phone', 'message'};
    final keys = RemoteContactRepository.payload(_message).keys.toSet();
    expect(keys, contract);
    // TS-only extra: the `website` honeypot (:54-57) rejects any submission
    // carrying it — the client must NEVER send it.
    expect(keys, isNot(contains('website')));
  });
}
