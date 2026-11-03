import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// ACCOUNT-FULL (Task D, 2026-10-07): coverage for the account surface on
/// `SupabaseAuthClient`  the `SupabaseAccountApi` extension (getUser /
/// updateUser / passkeyList / passkeyRename / passkeyDelete) + the DTO
/// null-safe parsing + the 404 refinement for the management endpoints.
///
/// Same house pattern as `passkey_client_test.dart`: a hand-rolled
/// [HttpClientAdapter] (core has NO http_mock_adapter and test sessions
/// cannot add deps) records every request and replays a scripted response,
/// so the production `dio.get/put/patch/delete` path  including the
/// DioException → SupabaseAuthException mapping  runs unmodified.

/// Server error body marker  the mapping must never echo server text.
const _marker = 'server-account-detail';

class _RecordedRequest {
  final String method;
  final String url;
  final Map<String, Object?> headers;
  final Object? body;

  _RecordedRequest({
    required this.method,
    required this.url,
    required this.headers,
    required this.body,
  });
}

class _ScriptedAdapter implements HttpClientAdapter {
  final List<_RecordedRequest> requests = [];
  final int statusCode;
  final Object? body;

  _ScriptedAdapter({required this.statusCode, required this.body});

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _RecordedRequest(
        method: options.method,
        url: options.uri.toString(),
        headers: options.headers.map(
          // Normalize keys: dio preserves the caller's case ('Authorization'),
          // the HTTP contract is case-insensitive.
          (k, v) => MapEntry(k.toLowerCase(), v),
        ),
        body: options.data,
      ),
    );
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

(_ScriptedAdapter, SupabaseAuthClient) _client({
  required int status,
  required Object? body,
}) {
  final adapter = _ScriptedAdapter(statusCode: status, body: body);
  final dio = Dio();
  dio.httpClientAdapter = adapter;
  return (
    adapter,
    SupabaseAuthClient(
      dio: dio,
      supabaseUrl: 'https://test.supabase.co',
      anonKey: 'anon-test-key',
    ),
  );
}

const _userJson = <String, Object?>{
  'id': 'user-9',
  'email': 'mostafa@adawy.com',
  'user_metadata': {'display_name': 'مصطفى'},
  'created_at': '2026-01-05T10:00:00Z',
};

Future<SupabaseAuthException> _thrown(Future<Object?> Function() run) async {
  try {
    await run();
  } on SupabaseAuthException catch (e) {
    return e;
  }
  fail('expected SupabaseAuthException');
}

void main() {
  group('getUser', () {
    test('parses the GoTrue user + rides apikey AND Bearer headers', () async {
      final (adapter, client) = _client(status: 200, body: _userJson);
      final user = await client.getUser(accessToken: 'jwt-user');
      expect(user.id, 'user-9');
      expect(user.email, 'mostafa@adawy.com');
      expect(user.displayName, 'مصطفى');
      expect(user.createdAt, DateTime.utc(2026, 1, 5, 10));
      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.url, 'https://test.supabase.co/auth/v1/user');
      expect(req.headers['apikey'], 'anon-test-key');
      expect(req.headers['authorization'], 'Bearer jwt-user');
    });

    test('null-safe parsing: missing display_name → null, malformed created_at '
        '→ null (never a throw on an untrusted body)', () async {
      final (_, client) = _client(
        status: 200,
        body: <String, Object?>{
          'id': 'user-1',
          'email': 'u@adawy.test',
          'user_metadata': <String, Object?>{},
          'created_at': 'not-a-date',
        },
      );
      final user = await client.getUser(accessToken: 'jwt-user');
      expect(user.id, 'user-1');
      expect(user.email, 'u@adawy.test');
      expect(user.displayName, isNull);
      expect(user.createdAt, isNull);
    });

    test('non-map body → stable shape error (never a crash)', () async {
      final (_, client) = _client(status: 200, body: <Object?>['nope']);
      final e = await _thrown(() => client.getUser(accessToken: 'jwt-user'));
      expect(e.message, 'unexpected user response shape');
    });
  });

  group('updateUser', () {
    test('password only: body carries password, NO data key', () async {
      final (adapter, client) = _client(status: 200, body: _userJson);
      await client.updateUser(accessToken: 'jwt-u', password: 'New#12345');
      final body = adapter.requests.single.body! as Map<String, Object?>;
      expect(body['password'], 'New#12345');
      expect(body.containsKey('data'), isFalse);
      expect(adapter.requests.single.method, 'PUT');
      expect(
        adapter.requests.single.url,
        'https://test.supabase.co/auth/v1/user',
      );
    });

    test('data only: body carries data, NO password key', () async {
      final (adapter, client) = _client(status: 200, body: _userJson);
      await client.updateUser(
        accessToken: 'jwt-u',
        data: {'display_name': 'م'},
      );
      final body = adapter.requests.single.body! as Map<String, Object?>;
      expect(body['data'], {'display_name': 'م'});
      expect(body.containsKey('password'), isFalse);
    });

    test('both: one PUT carries both fields', () async {
      final (adapter, client) = _client(status: 200, body: _userJson);
      await client.updateUser(
        accessToken: 'jwt-u',
        password: 'New#12345',
        data: {'display_name': 'م'},
      );
      final body = adapter.requests.single.body! as Map<String, Object?>;
      expect(body['password'], 'New#12345');
      expect(body['data'], {'display_name': 'م'});
    });

    test('neither → ArgumentError (a bare PUT has no meaning)', () async {
      final (_, client) = _client(status: 200, body: _userJson);
      await expectLater(
        client.updateUser(accessToken: 'jwt-u'),
        throwsArgumentError,
      );
    });

    test('empty password counts as absent → ArgumentError', () async {
      final (_, client) = _client(status: 200, body: _userJson);
      await expectLater(
        client.updateUser(accessToken: 'jwt-u', password: ''),
        throwsArgumentError,
      );
    });

    test('maps the updated user back on 200', () async {
      final (_, client) = _client(status: 200, body: _userJson);
      final user = await client.updateUser(
        accessToken: 'jwt-u',
        password: 'New#12345',
      );
      expect(user.id, 'user-9');
      expect(user.email, 'mostafa@adawy.com');
    });
  });

  group('passkeyList', () {
    test('200 empty array → empty list (a fresh user is valid)', () async {
      final (adapter, client) = _client(status: 200, body: <Object?>[]);
      final list = await client.passkeyList(accessToken: 'jwt-pk');
      expect(list, isEmpty);
      final req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.url, 'https://test.supabase.co/auth/v1/passkeys');
      expect(req.headers['apikey'], 'anon-test-key');
      expect(req.headers['authorization'], 'Bearer jwt-pk');
    });

    test(
      'maps items  null lastUsedAt allowed, malformed dates degrade',
      () async {
        final (_, client) = _client(
          status: 200,
          body: <Object?>[
            <String, Object?>{
              'id': 'pk-1',
              'friendly_name': 'لابتوب',
              'created_at': '2026-01-02T03:04:05Z',
            },
            <String, Object?>{
              'id': 'pk-2',
              'friendly_name': 'backup',
              'created_at': 'bad-date',
              'last_used_at': '2026-02-03T04:05:06Z',
            },
          ],
        );
        final list = await client.passkeyList(accessToken: 'jwt-pk');
        expect(list, hasLength(2));
        expect(list[0].id, 'pk-1');
        expect(list[0].friendlyName, 'لابتوب');
        expect(list[0].createdAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
        expect(list[0].lastUsedAt, isNull);
        expect(list[1].id, 'pk-2');
        expect(list[1].lastUsedAt, DateTime.utc(2026, 2, 3, 4, 5, 6));
        expect(list[1].createdAt, isNull);
      },
    );

    test('non-array body → stable shape error', () async {
      final (_, client) = _client(status: 200, body: _userJson);
      final e = await _thrown(() => client.passkeyList(accessToken: 'jwt-pk'));
      expect(e.message, 'unexpected passkey list shape');
    });
  });

  group('passkeyRename', () {
    test(
      'PATCH + {friendly_name} on the passkey path (THE method, Task A)',
      () async {
        final (adapter, client) = _client(
          status: 200,
          body: <String, Object?>{},
        );
        await client.passkeyRename(
          accessToken: 'jwt-r',
          passkeyId: 'pk-9',
          friendlyName: 'جهاز جديد',
        );
        final req = adapter.requests.single;
        expect(req.method, 'PATCH');
        expect(req.url, 'https://test.supabase.co/auth/v1/passkeys/pk-9');
        expect(req.headers['apikey'], 'anon-test-key');
        expect(req.headers['authorization'], 'Bearer jwt-r');
        expect(req.body, {'friendly_name': 'جهاز جديد'});
      },
    );
  });

  group('passkeyDelete', () {
    test('DELETE on the passkey path with Bearer + apikey', () async {
      final (adapter, client) = _client(status: 200, body: <String, Object?>{});
      await client.passkeyDelete(accessToken: 'jwt-d', passkeyId: 'pk-9');
      final req = adapter.requests.single;
      expect(req.method, 'DELETE');
      expect(req.url, 'https://test.supabase.co/auth/v1/passkeys/pk-9');
      expect(req.headers['apikey'], 'anon-test-key');
      expect(req.headers['authorization'], 'Bearer jwt-d');
    });
  });

  group('error mapping  the 404 refinement', () {
    test(
      'rename 404 {error_code: validation_failed} → the stable '
      'webauthn_credential_not_found token, status 404, no body echo',
      () async {
        final (_, client) = _client(
          status: 404,
          body: <String, Object?>{
            'error_code': 'validation_failed',
            'msg': _marker,
          },
        );
        final e = await _thrown(
          () => client.passkeyRename(
            accessToken: 'jwt-r',
            passkeyId: 'unknown',
            friendlyName: 'x',
          ),
        );
        expect(e.message, 'auth.gotrue_passkey_webauthn_credential_not_found');
        expect(e.statusCode, 404);
        expect(e.message, isNot(contains(_marker)));
        expect(e.toString(), isNot(contains(_marker)));
      },
    );

    test('delete 404 same shape → same stable token', () async {
      final (_, client) = _client(
        status: 404,
        body: <String, Object?>{'code': 'validation_failed', 'msg': _marker},
      );
      final e = await _thrown(
        () => client.passkeyDelete(accessToken: 'jwt-d', passkeyId: 'unknown'),
      );
      expect(e.message, 'auth.gotrue_passkey_webauthn_credential_not_found');
      expect(e.statusCode, 404);
    });

    test(
      'list 404 same shape → same stable token (management GET refined too)',
      () async {
        final (_, client) = _client(
          status: 404,
          body: <String, Object?>{'error_code': 'validation_failed'},
        );
        final e = await _thrown(
          () => client.passkeyList(accessToken: 'jwt-pk'),
        );
        expect(e.message, 'auth.gotrue_passkey_webauthn_credential_not_found');
        expect(e.statusCode, 404);
      },
    );

    test('other management failures keep the generic status mapping', () async {
      final (_, client) = _client(
        status: 500,
        body: <String, Object?>{'msg': _marker},
      );
      final e = await _thrown(
        () => client.passkeyRename(
          accessToken: 'jwt-r',
          passkeyId: 'pk-9',
          friendlyName: 'x',
        ),
      );
      expect(e.message, 'auth.gotrue_http_500');
      expect(e.statusCode, 500);
    });
  });
}
