import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// MFA (2026-11-07): the TOTP factors surface on `SupabaseAuthClient`.
/// Pins the wire shapes the GoTrue v2 factors API expects (enroll / challenge
/// / verify / list / unenroll), the `aal2` session returned by verify, and the
/// stable token mapping for the documented MFA error codes (never the raw
/// server text). Same scripted-adapter harness as auth_account_client_test.
void main() {
  const marker = 'server-mfa-detail';

  (_ScriptedAdapter, SupabaseAuthClient) client({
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

  const sessionJson = <String, Object?>{
    'access_token': 'aal2-access',
    'refresh_token': 'aal2-refresh',
    'expires_in': 3600,
    'user': {'id': 'user-9', 'email': 'admin@adawy.com'},
  };

  test(
    'mfaFactors: GET /factors with Bearer, parses verified + pending',
    () async {
      final (adapter, c) = client(
        status: 200,
        body: [
          {
            'id': 'f-1',
            'friendly_name': 'Phone',
            'factor_type': 'totp',
            'status': 'verified',
          },
          {
            'id': 'f-2',
            'friendly_name': 'Backup',
            'factor_type': 'totp',
            'status': 'unverified',
          },
        ],
      );
      final factors = await c.mfaFactors(accessToken: 'user-jwt');
      expect(factors.map((f) => f.id), ['f-1', 'f-2']);
      expect(factors.first.isVerified, isTrue);
      expect(factors.last.isVerified, isFalse);
      expect(adapter.requests.single.method, 'GET');
      expect(
        adapter.requests.single.url,
        'https://test.supabase.co/auth/v1/factors',
      );
      expect(
        adapter.requests.single.headers['authorization'],
        'Bearer user-jwt',
      );
      expect(adapter.requests.single.headers['apikey'], 'anon-test-key');
    },
  );

  test(
    'mfaEnroll: POST {factor_type, friendly_name}, returns secret + QR',
    () async {
      final (adapter, c) = client(
        status: 200,
        body: {
          'id': 'f-3',
          'type': 'totp',
          'friendly_name': 'Authenticator app',
          'totp': {
            'qr_code': 'data:image/svg+xml;utf-8,<svg/>',
            'secret': 'JBSWY3DPEHPK3PXP',
            'uri':
                'otpauth://totp/Adawy:admin@adawy.com?secret=JBSWY3DPEHPK3PXP',
          },
        },
      );
      final e = await c.mfaEnroll(accessToken: 'user-jwt');
      expect(e.id, 'f-3');
      expect(e.secret, 'JBSWY3DPEHPK3PXP');
      expect(e.qrCode, startsWith('data:image/svg+xml'));
      expect(e.uri, startsWith('otpauth://totp/'));
      final req = adapter.requests.single;
      expect(req.method, 'POST');
      expect(req.body, {
        'factor_type': 'totp',
        'friendly_name': 'Authenticator app',
      });
      // toString never leaks the shared secret.
      expect(e.toString(), isNot(contains('JBSWY3DP')));
    },
  );

  test(
    'mfaEnroll: a body without totp.secret is a stable shape error',
    () async {
      final (_, c) = client(
        status: 200,
        body: {'id': 'f-4', 'totp': <String, Object?>{}},
      );
      await expectLater(
        () => c.mfaEnroll(accessToken: 'jwt'),
        throwsA(isA<SupabaseAuthException>()),
      );
    },
  );

  test('mfaChallenge: POST /factors/{id}/challenge, parses expiry', () async {
    final (adapter, c) = client(
      status: 200,
      body: {'id': 'ch-1', 'expires_at': 1762500000},
    );
    final ch = await c.mfaChallenge(accessToken: 'user-jwt', factorId: 'f-3');
    expect(ch.id, 'ch-1');
    expect(ch.expiresAt?.isUtc, isTrue);
    expect(
      adapter.requests.single.url,
      'https://test.supabase.co/auth/v1/factors/f-3/challenge',
    );
  });

  test('mfaVerify: POST {challenge_id, code} → full aal2 session', () async {
    final (adapter, c) = client(status: 200, body: sessionJson);
    final s = await c.mfaVerify(
      accessToken: 'user-jwt',
      factorId: 'f-3',
      challengeId: 'ch-1',
      code: '123456',
    );
    expect(s.accessToken, 'aal2-access');
    expect(s.refreshToken, 'aal2-refresh');
    expect(s.userId, 'user-9');
    final req = adapter.requests.single;
    expect(req.url, 'https://test.supabase.co/auth/v1/factors/f-3/verify');
    expect(req.body, {'challenge_id': 'ch-1', 'code': '123456'});
  });

  test(
    'mfaVerify: 422 mfa_verification_failed → stable token, no body echo',
    () async {
      const markerLocal = marker;
      final (_, c) = client(
        status: 422,
        body: {'error_code': 'mfa_verification_failed', 'msg': markerLocal},
      );
      final e = await _thrown(
        () => c.mfaVerify(
          accessToken: 'jwt',
          factorId: 'f',
          challengeId: 'ch',
          code: '000000',
        ),
      );
      expect(e.message, 'auth.gotrue_mfa_mfa_verification_failed');
      expect(e.message, isNot(contains(markerLocal)));
      expect(e.statusCode, 422);
    },
  );

  test(
    'mfaVerify: a 400 without a machine code maps to the status token',
    () async {
      final (_, c) = client(status: 400, body: {'msg': marker});
      final e = await _thrown(
        () => c.mfaVerify(
          accessToken: 'jwt',
          factorId: 'f',
          challengeId: 'ch',
          code: '000000',
        ),
      );
      expect(e.message, isNot(contains(marker)));
      expect(e.statusCode, 400);
    },
  );

  test('mfaUnenroll: DELETE /factors/{id} with Bearer', () async {
    final (adapter, c) = client(status: 200, body: <String, Object?>{});
    await c.mfaUnenroll(accessToken: 'user-jwt', factorId: 'f-3');
    final req = adapter.requests.single;
    expect(req.method, 'DELETE');
    expect(req.url, 'https://test.supabase.co/auth/v1/factors/f-3');
    expect(req.headers['authorization'], 'Bearer user-jwt');
  });

  test('mfaFactors: 401 insufficient_aal → stable token', () async {
    final (_, c) = client(
      status: 401,
      body: {'code': 'insufficient_aal', 'msg': marker},
    );
    final e = await _thrown(() => c.mfaFactors(accessToken: 'aal1-jwt'));
    expect(e.message, 'auth.gotrue_mfa_insufficient_aal');
    expect(e.statusCode, 401);
  });
}

Future<SupabaseAuthException> _thrown(Future<Object?> Function() run) async {
  try {
    await run();
  } on SupabaseAuthException catch (e) {
    return e;
  }
  fail('expected SupabaseAuthException');
}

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
        headers: options.headers.map((k, v) => MapEntry(k.toLowerCase(), v)),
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
