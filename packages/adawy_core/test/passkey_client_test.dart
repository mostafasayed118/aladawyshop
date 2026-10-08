import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// PASSKEY-AUTH (Task 4): coverage for the four two-step GoTrue passkey
/// endpoints on `SupabaseAuthClient`.
///
/// Same house pattern as `supabase_auth_client_errors_test.dart`: a
/// hand-rolled [HttpClientAdapter] (core has NO http_mock_adapter and
/// test sessions cannot add deps) records every request and replays a
/// scripted response, so the production `dio.post` path — including the
/// DioException → SupabaseAuthException mapping — runs unmodified.

/// Server error body marker — the mapping must never echo server text.
const _marker = 'server-passkey-detail';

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

/// GoTrue authentication/verify success body — same shape as the password
/// grant (the passkey grant lands a FULL session).
const _sessionJson = <String, Object?>{
  'access_token': 'passkey-access',
  'refresh_token': 'passkey-refresh',
  'expires_in': 3600,
  'user': {'id': 'user-1', 'email': 'passkey@adawy.test'},
};

const _creationOptions = <String, Object?>{
  'rpId': 'aladawyshop.com',
  'challenge': 'b64-challenge',
  'rp': {'id': 'aladawyshop.com', 'name': 'Adawy'},
  'user': {'id': 'b64-user'},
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
  group('passkeyAuthenticationOptions', () {
    test(
      'parses challenge_id + options (rpId carried, nested maps json-ready) '
      'and rides the apikey header ONLY',
      () async {
        final (adapter, client) = _client(
          status: 200,
          body: <String, Object?>{
            'challenge_id': 'challenge-1',
            'options': _creationOptions,
          },
        );
        final options = await client.passkeyAuthenticationOptions();
        expect(options.challengeId, 'challenge-1');
        expect(options.options['rpId'], 'aladawyshop.com');
        // _jsonReadyMap contract: the platform-authenticator factories
        // hard-cast nested `rp`/`user` to Map<String, dynamic> — a custom
        // transport must not be able to break that.
        final rp = options.options['rp']! as Map<String, Object?>;
        expect(rp['id'], 'aladawyshop.com');
        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(
          req.url,
          'https://test.supabase.co/auth/v1/passkeys/authentication/options',
        );
        expect(req.headers['apikey'], 'anon-test-key');
        // LIVE-VERIFIED posture: anon options call carries NO Bearer.
        expect(req.headers.containsKey('authorization'), isFalse);
      },
    );

    test('400 passkey_disabled → stable token, no server-text echo', () async {
      final (_, client) = _client(
        status: 400,
        body: <String, Object?>{
          'error_code': 'passkey_disabled',
          'msg': _marker,
        },
      );
      final e = await _thrown(client.passkeyAuthenticationOptions);
      expect(e.message, 'auth.gotrue_passkey_passkey_disabled');
      expect(e.statusCode, 400);
      expect(e.message, isNot(contains(_marker)));
      expect(e.toString(), isNot(contains(_marker)));
    });

    test('400 without a machine code falls back to the status token', () async {
      final (_, client) = _client(
        status: 400,
        body: <String, Object?>{'error_description': _marker},
      );
      final e = await _thrown(client.passkeyAuthenticationOptions);
      expect(e.message, 'auth.gotrue_credentials');
      expect(e.statusCode, 400);
      expect(e.toString(), isNot(contains(_marker)));
    });
  });

  group('passkeyRegistrationOptions', () {
    test('sends Authorization Bearer + apikey to the registration/options path', () async {
      final (adapter, client) = _client(
        status: 200,
        body: <String, Object?>{
          'challenge_id': 'challenge-2',
          'options': _creationOptions,
        },
      );
      final options = await client.passkeyRegistrationOptions(
        accessToken: 'jwt-access',
      );
      expect(options.challengeId, 'challenge-2');
      final req = adapter.requests.single;
      expect(
        req.url,
        'https://test.supabase.co/auth/v1/passkeys/registration/options',
      );
      expect(req.headers['apikey'], 'anon-test-key');
      expect(req.headers['authorization'], 'Bearer jwt-access');
    });
  });

  group('passkeyVerifyAuthentication', () {
    test('maps the session JSON and posts challenge_id + credential', () async {
      final (adapter, client) = _client(status: 200, body: _sessionJson);
      const credential = <String, Object?>{
        'id': 'cred-1',
        'rawId': 'cred-1',
        'type': 'public-key',
        'response': <String, Object?>{
          'clientDataJSON': 'cdj',
          'authenticatorData': 'ad',
          'signature': 'sig',
        },
      };
      final session = await client.passkeyVerifyAuthentication(
        challengeId: 'challenge-9',
        credential: credential,
      );
      expect(session.accessToken, 'passkey-access');
      expect(session.refreshToken, 'passkey-refresh');
      expect(session.userId, 'user-1');
      expect(session.email, 'passkey@adawy.test');
      expect(session.expiresIn, 3600);
      final req = adapter.requests.single;
      expect(
        req.url,
        'https://test.supabase.co/auth/v1/passkeys/authentication/verify',
      );
      final body = req.body! as Map<String, Object?>;
      expect(body['challenge_id'], 'challenge-9');
      expect(body['credential'], credential);
    });

    test('400 webauthn_verification_failed → stable token', () async {
      final (_, client) = _client(
        status: 400,
        body: <String, Object?>{
          'error_code': 'webauthn_verification_failed',
          'msg': _marker,
        },
      );
      final e = await _thrown(
        () => client.passkeyVerifyAuthentication(
          challengeId: 'c',
          credential: const {'id': 'cred'},
        ),
      );
      expect(e.message, 'auth.gotrue_passkey_webauthn_verification_failed');
      expect(e.statusCode, 400);
      expect(e.toString(), isNot(contains(_marker)));
    });
  });

  group('account parsing contract (REVIEW-FIX F4)', () {
    test(
      'passkeyList: ill-typed (42) + missing friendly_name → null name, '
      'no throw',
      () async {
        final (_, client) = _client(
          status: 200,
          body: <Object?>[
            <String, Object?>{
              'id': 'pk-1',
              'friendly_name': 42,
              'created_at': '2026-01-02T03:04:05Z',
            },
            <String, Object?>{
              'id': 'pk-2',
              'created_at': '2026-01-02T03:04:05Z',
            },
          ],
        );
        final list = await client.passkeyList(accessToken: 'jwt');
        expect(list, hasLength(2));
        expect(list[0].id, 'pk-1');
        expect(list[0].friendlyName, isNull);
        expect(list[1].id, 'pk-2');
        expect(list[1].friendlyName, isNull);
      },
    );

    test('getUser: ill-typed display_name → null, no throw', () async {
      final (_, client) = _client(
        status: 200,
        body: <String, Object?>{
          'id': 'user-1',
          'email': 'u@adawy.test',
          'user_metadata': <String, Object?>{'display_name': 42},
        },
      );
      final user = await client.getUser(accessToken: 'jwt');
      expect(user.id, 'user-1');
      expect(user.displayName, isNull);
    });
  });
}
