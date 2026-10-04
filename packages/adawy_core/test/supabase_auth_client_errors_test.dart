import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coverage for the GoTrue error mapper in `SupabaseAuthClient`
/// (audit-2026-10-04 #3 residual): the thrown `message` must be a STABLE
/// DIAGNOSTIC TOKEN keyed by status code — no bilingual UI text and NO echo
/// of the server's error body (poisoned here with a marker string and proven
/// absent from both `message` and `toString()`).
const _marker = 'server-exploded-detail';

/// Adapter that fails every request with a pre-built DioException whose
/// response body carries the marker — the real dio.post path runs, so the
/// mapping under test is the production one.
class _ThrowingAdapter implements HttpClientAdapter {
  final DioExceptionType type;
  final int? statusCode;
  final Object? body;

  _ThrowingAdapter({required this.type, this.statusCode, this.body});

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    throw DioException(
      requestOptions: options,
      type: type,
      response: statusCode == null
          ? null
          : Response<Object>(
              requestOptions: options,
              statusCode: statusCode,
              data: body,
            ),
    );
  }
}

SupabaseAuthClient _clientWith(_ThrowingAdapter adapter) {
  final dio = Dio();
  dio.httpClientAdapter = adapter;
  return SupabaseAuthClient(
    dio: dio,
    supabaseUrl: 'https://test.supabase.co',
    anonKey: 'anon-test-key',
  );
}

Future<SupabaseAuthException> _thrown(Future<Object?> Function() run) async {
  try {
    await run();
  } on SupabaseAuthException catch (e) {
    return e;
  }
  fail('expected SupabaseAuthException');
}

void _expectNoEcho(SupabaseAuthException e) {
  expect(e.message, isNot(contains(_marker)));
  expect(e.toString(), isNot(contains(_marker)));
}

void main() {
  group('signInWithPassword error tokens (status-keyed, no echo)', () {
    test('400 → auth.gotrue_credentials', () async {
      final e = await _thrown(
        () => _clientWith(
          _ThrowingAdapter(
            type: DioExceptionType.badResponse,
            statusCode: 400,
            body: {'error_description': _marker},
          ),
        ).signInWithPassword(email: 'a@b.c', password: 'x'),
      );
      expect(e.message, 'auth.gotrue_credentials');
      expect(e.statusCode, 400);
      _expectNoEcho(e);
    });

    test('401 → auth.gotrue_credentials', () async {
      final e = await _thrown(
        () => _clientWith(
          _ThrowingAdapter(
            type: DioExceptionType.badResponse,
            statusCode: 401,
            body: {'msg': _marker},
          ),
        ).signInWithPassword(email: 'a@b.c', password: 'x'),
      );
      expect(e.message, 'auth.gotrue_credentials');
      expect(e.statusCode, 401);
      _expectNoEcho(e);
    });

    test('422 → auth.gotrue_email_unconfirmed', () async {
      final e = await _thrown(
        () => _clientWith(
          _ThrowingAdapter(
            type: DioExceptionType.badResponse,
            statusCode: 422,
            body: {'error': _marker},
          ),
        ).signInWithPassword(email: 'a@b.c', password: 'x'),
      );
      expect(e.message, 'auth.gotrue_email_unconfirmed');
      expect(e.statusCode, 422);
      _expectNoEcho(e);
    });

    test('429 → auth.gotrue_rate_limited', () async {
      final e = await _thrown(
        () => _clientWith(
          _ThrowingAdapter(
            type: DioExceptionType.badResponse,
            statusCode: 429,
            body: {'error_description': _marker},
          ),
        ).signInWithPassword(email: 'a@b.c', password: 'x'),
      );
      expect(e.message, 'auth.gotrue_rate_limited');
      expect(e.statusCode, 429);
      _expectNoEcho(e);
    });

    test('503 (unmapped status) → auth.gotrue_http_503', () async {
      final e = await _thrown(
        () => _clientWith(
          _ThrowingAdapter(
            type: DioExceptionType.badResponse,
            statusCode: 503,
            body: {'msg': _marker},
          ),
        ).signInWithPassword(email: 'a@b.c', password: 'x'),
      );
      expect(e.message, 'auth.gotrue_http_503');
      expect(e.statusCode, 503);
      _expectNoEcho(e);
    });

    test('no response (connection error) → auth.gotrue_network', () async {
      final e = await _thrown(
        () => _clientWith(
          _ThrowingAdapter(type: DioExceptionType.connectionError),
        ).signInWithPassword(email: 'a@b.c', password: 'x'),
      );
      expect(e.message, 'auth.gotrue_network');
      expect(e.statusCode, isNull);
      _expectNoEcho(e);
    });
  });

  test('signUp rides the same token mapper (400)', () async {
    final e = await _thrown(
      () => _clientWith(
        _ThrowingAdapter(
          type: DioExceptionType.badResponse,
          statusCode: 400,
          body: {'error_description': _marker},
        ),
      ).signUp(email: 'a@b.c', password: 'x'),
    );
    expect(e.message, 'auth.gotrue_credentials');
    expect(e.statusCode, 400);
    _expectNoEcho(e);
  });

  test('refresh rides the same token mapper (401)', () async {
    final e = await _thrown(
      () => _clientWith(
        _ThrowingAdapter(
          type: DioExceptionType.badResponse,
          statusCode: 401,
          body: {'msg': _marker},
        ),
      ).refresh(refreshToken: 'r'),
    );
    expect(e.message, 'auth.gotrue_credentials');
    expect(e.statusCode, 401);
    _expectNoEcho(e);
  });
}
