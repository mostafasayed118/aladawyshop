import 'dart:convert';
import 'dart:io';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// ACCOUNT-FULL (Task D, 2026-10-07): repository coverage for the account
/// wrappers (`AccountRepository` extension), the `signOutServer` revoke and
/// the `AuthCubit.logout` integration. Zero platform channels, zero new deps.
///
/// SEAM DISCIPLINE: the account surface (`getUser`/`updateUser`/`passkeyList`
/// /`passkeyRename`/`passkeyDelete`) are EXTENSION members
/// (`SupabaseAccountApi`)  statically dispatched, so a [SupabaseAuthClient]
/// subclass CANNOT override them (the passkey_repository_test trick only
/// works for real class members). adawy_auth has no direct dio dependency,
/// so the core adapter pattern is unavailable here too. The honest fake is a
/// REAL client over a LOOPBACK [HttpServer] scripting responses per
/// method+path and recording every request  the production Dio stack runs
/// unmodified. Storage is the house in-memory fake. Self-contained file.

/// In-memory storage  SecureStorageService needs a platform channel.
class _Memory extends FlutterSecureStorage {
  final map = <String, String>{};
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map[key];
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map.clear();
}

const _testConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

/// Server error body marker  the mapping must never echo server text.
const _marker = 'server-account-detail';

class _RecordedRequest {
  final String method;
  final String path;
  final String? authorization;
  final Object? body;
  _RecordedRequest(this.method, this.path, this.authorization, this.body);
}

/// Loopback GoTrue: scripts a queue of (status, body) per
/// `'METHOD /path'` key (the LAST entry repeats) and records every request.
class _LoopbackGoTrue {
  final HttpServer _server;
  final Map<String, List<(int, Object?)>> routes;
  final requests = <_RecordedRequest>[];

  _LoopbackGoTrue._(this._server, this.routes) {
    _server.listen(_handle);
  }

  static Future<_LoopbackGoTrue> start(
    Map<String, List<(int, Object?)>> routes,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return _LoopbackGoTrue._(server, routes);
  }

  String get url => 'http://127.0.0.1:${_server.port}';

  (int, Object?) _next(String key) {
    final queue = routes[key];
    if (queue == null || queue.isEmpty) return (200, <String, Object?>{});
    if (queue.length == 1) return queue.single;
    return queue.removeAt(0);
  }

  Future<void> _handle(HttpRequest req) async {
    final rawBody = await utf8.decoder.bind(req).join();
    requests.add(
      _RecordedRequest(
        req.method,
        req.uri.path,
        req.headers.value('authorization'),
        rawBody.isEmpty ? null : jsonDecode(rawBody),
      ),
    );
    final (status, payload) = _next('${req.method} ${req.uri.path}');
    req.response.statusCode = status;
    req.response.headers.contentType = ContentType.json;
    req.response.write(jsonEncode(payload));
    await req.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

const _userJson = <String, Object?>{
  'id': 'user-9',
  'email': 'mostafa@adawy.com',
  'user_metadata': {'display_name': 'مصطفى'},
  'created_at': '2026-01-05T10:00:00Z',
};

AuthRepository _repo(
  SecureStorageService store, {
  SupabaseAuthClient? backend,
  // bio = null → LocalAuthentication() default, constructed but never called
  // (no channel touch  login_page_test.dart precedent).
}) => AuthRepository(store, _testConfig, null, backend, null);

Future<(SecureStorageService, SupabaseAuthClient, _LoopbackGoTrue)> _backend(
  Map<String, List<(int, Object?)>> routes,
) async {
  final gotrue = await _LoopbackGoTrue.start(routes);
  final dio = DioFactory.create(
    company: CompanyConfig('supplies'),
    secureStorage: SecureStorageService(_Memory()),
    enableLogging: false,
    // Tests never wait out the 2s/8s/30s GET-retry backoff.
    retrySleeper: (_) async {},
  );
  return (
    SecureStorageService(_Memory()),
    SupabaseAuthClient(
      dio: dio,
      supabaseUrl: gotrue.url,
      anonKey: 'anon-test-key',
    ),
    gotrue,
  );
}

Future<SecureStorageService> _sessionStore(String accessToken) async {
  final store = SecureStorageService(_Memory());
  await store.saveSupabaseSession(accessToken: accessToken, refreshToken: 'r');
  return store;
}

AuthFailure _leftOf(Either<AuthFailure, Object?> r) =>
    r.fold((f) => f, (Object? _) => fail('expected Left'));

void main() {
  group('account wrappers  no-session guard (fail closed)', () {
    test(
      'store.token() null → every wrapper Left(passkey_no_session) with its '
      'OWN failCode (fix: guard honors failCode); backend never called',
      () async {
        final store = SecureStorageService(_Memory());
        final (_, backend, gotrue) = await _backend({
          'GET /auth/v1/user': [(200, _userJson)],
        });
        addTearDown(gotrue.close);
        final repo = _repo(store, backend: backend);

        // Default failCode (accountUpdateFailed): the mutation wrappers.
        for (final r in [
          await repo.updateDisplayName('name'),
          await repo.updatePassword('password'),
          await repo.renamePasskey('pk-1', 'name'),
          await repo.deletePasskey('pk-1'),
        ]) {
          final f = _leftOf(r);
          expect(f.message, 'auth.passkey_no_session');
          expect(f.code, AuthErrorCode.accountUpdateFailed);
        }
        // Load-flavored wrappers carry their own failCode in the guard.
        final lf = _leftOf(await repo.getUserAccount());
        expect(lf.message, 'auth.passkey_no_session');
        expect(lf.code, AuthErrorCode.accountLoadFailed);
        expect(gotrue.requests, isEmpty);
      },
    );

    test(
      'listPasskeys no-session guard: same token, backend never called',
      () async {
        final store = SecureStorageService(_Memory());
        final (_, backend, gotrue) = await _backend({
          'GET /auth/v1/passkeys': [(200, <Object?>[])],
        });
        addTearDown(gotrue.close);
        final f = _leftOf(await _repo(store, backend: backend).listPasskeys());
        expect(f.message, 'auth.passkey_no_session');
        // FIX (logout-revoke session): _accountCall's no-session guard now
        // honors its failCode param  listPasskeys carries accountLoadFailed.
        expect(f.code, AuthErrorCode.accountLoadFailed);
        expect(gotrue.requests, isEmpty);
      },
    );

    test(
      'auth == null (demo build) → same no-session shape, no throw',
      () async {
        final store = SecureStorageService(_Memory());
        final f = _leftOf(await _repo(store).getUserAccount());
        expect(f.message, 'auth.passkey_no_session');
        // Fix: the guard honors failCode  getUserAccount is load-flavored.
        expect(f.code, AuthErrorCode.accountLoadFailed);
      },
    );
  });

  group('account wrappers  happy paths (delegate with the stored token)', () {
    test(
      'getUserAccount → GET /auth/v1/user with Bearer token, maps the user',
      () async {
        final store = await _sessionStore('jwt-account');
        final (_, backend, gotrue) = await _backend({
          'GET /auth/v1/user': [(200, _userJson)],
        });
        addTearDown(gotrue.close);
        final r = await _repo(store, backend: backend).getUserAccount();
        r.fold((f) => fail('expected Right: ${f.code}'), (user) {
          expect(user.id, 'user-9');
          expect(user.email, 'mostafa@adawy.com');
          expect(user.displayName, 'مصطفى');
          expect(user.createdAt, DateTime.utc(2026, 1, 5, 10));
        });
        final req = gotrue.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/auth/v1/user');
        expect(req.authorization, 'Bearer jwt-account');
      },
    );

    test(
      'updateDisplayName trims + PUTs the data payload with the stored token',
      () async {
        final store = await _sessionStore('jwt-name');
        final (_, backend, gotrue) = await _backend({
          'PUT /auth/v1/user': [(200, _userJson)],
        });
        addTearDown(gotrue.close);
        final r = await _repo(
          store,
          backend: backend,
        ).updateDisplayName('  مصطفى  ');
        expect(r.isRight(), isTrue);
        final req = gotrue.requests.single;
        expect(req.method, 'PUT');
        expect(req.path, '/auth/v1/user');
        expect(req.authorization, 'Bearer jwt-name');
        final body = req.body! as Map<String, Object?>;
        expect(body['data'], {'display_name': 'مصطفى'});
        expect(body.containsKey('password'), isFalse);
      },
    );

    test(
      'updatePassword PUTs the password payload with the stored token',
      () async {
        final store = await _sessionStore('jwt-pass');
        final (_, backend, gotrue) = await _backend({
          'PUT /auth/v1/user': [(200, _userJson)],
        });
        addTearDown(gotrue.close);
        final r = await _repo(
          store,
          backend: backend,
        ).updatePassword('New#12345');
        expect(r.isRight(), isTrue);
        final req = gotrue.requests.single;
        expect(req.method, 'PUT');
        expect(req.path, '/auth/v1/user');
        expect(req.authorization, 'Bearer jwt-pass');
        final body = req.body! as Map<String, Object?>;
        expect(body['password'], 'New#12345');
        expect(body.containsKey('data'), isFalse);
      },
    );

    test(
      'renamePasskey trims + PATCHes {friendly_name} on the passkey path',
      () async {
        final store = await _sessionStore('jwt-rename');
        final (_, backend, gotrue) = await _backend({
          'PATCH /auth/v1/passkeys/pk-9': [(200, <String, Object?>{})],
        });
        addTearDown(gotrue.close);
        final r = await _repo(
          store,
          backend: backend,
        ).renamePasskey('pk-9', '  الجهاز  ');
        expect(r.isRight(), isTrue);
        final req = gotrue.requests.single;
        expect(req.method, 'PATCH');
        expect(req.path, '/auth/v1/passkeys/pk-9');
        expect(req.authorization, 'Bearer jwt-rename');
        expect(req.body, {'friendly_name': 'الجهاز'});
      },
    );

    test(
      'deletePasskey DELETEs the passkey path with the stored token',
      () async {
        final store = await _sessionStore('jwt-del');
        final (_, backend, gotrue) = await _backend({
          'DELETE /auth/v1/passkeys/pk-9': [(200, <String, Object?>{})],
        });
        addTearDown(gotrue.close);
        final r = await _repo(store, backend: backend).deletePasskey('pk-9');
        expect(r.isRight(), isTrue);
        final req = gotrue.requests.single;
        expect(req.method, 'DELETE');
        expect(req.path, '/auth/v1/passkeys/pk-9');
        expect(req.authorization, 'Bearer jwt-del');
      },
    );

    test('listPasskeys returns the backend list', () async {
      final store = await _sessionStore('jwt-list');
      final (_, backend, gotrue) = await _backend({
        'GET /auth/v1/passkeys': [
          (
            200,
            <Object?>[
              <String, Object?>{
                'id': 'pk-1',
                'friendly_name': 'لابتوب',
                'created_at': '2026-01-02T03:04:05Z',
              },
            ],
          ),
        ],
      });
      addTearDown(gotrue.close);
      final r = await _repo(store, backend: backend).listPasskeys();
      r.fold(
        (f) => fail('expected Right: ${f.code}'),
        // PasskeyInfo has no structural ==  assert the mapped fields.
        (list) {
          expect(list, hasLength(1));
          expect(list.single.id, 'pk-1');
          expect(list.single.friendlyName, 'لابتوب');
          expect(list.single.createdAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
          expect(list.single.lastUsedAt, isNull);
        },
      );
      final req = gotrue.requests.single;
      expect(req.method, 'GET');
      expect(req.path, '/auth/v1/passkeys');
      expect(req.authorization, 'Bearer jwt-list');
    });
  });

  group('account wrappers  empty-mutation guard (client-side)', () {
    test(
      'empty display name / password / rename → Left, backend never called',
      () async {
        final store = await _sessionStore('jwt-x');
        final (_, backend, gotrue) = await _backend({
          'GET /auth/v1/user': [(200, _userJson)],
        });
        addTearDown(gotrue.close);
        final repo = _repo(store, backend: backend);

        for (final r in [
          await repo.updateDisplayName('   '),
          await repo.updatePassword(''),
          await repo.renamePasskey('pk-9', '   '),
        ]) {
          final f = _leftOf(r);
          expect(f.message, 'auth.account_update_failed');
          expect(f.code, AuthErrorCode.accountUpdateFailed);
        }
        expect(gotrue.requests, isEmpty);
      },
    );
  });

  group('account wrappers  error mapping (stable tokens only)', () {
    test(
      'backend load failure → Left account_load_failed / accountLoadFailed',
      () async {
        final store = await _sessionStore('jwt-e');
        final (_, backend, gotrue) = await _backend({
          'GET /auth/v1/user': [
            (500, <String, Object?>{'msg': _marker}),
          ],
        });
        addTearDown(gotrue.close);
        final f = _leftOf(
          await _repo(store, backend: backend).getUserAccount(),
        );
        expect(f.message, 'auth.account_load_failed');
        expect(f.code, AuthErrorCode.accountLoadFailed);
        // No backend-text echo.
        expect(f.message, isNot(contains(_marker)));
      },
    );

    test(
      'backend update failure → Left account_update_failed / accountUpdateFailed',
      () async {
        final store = await _sessionStore('jwt-e');
        final (_, backend, gotrue) = await _backend({
          'PUT /auth/v1/user': [
            (500, <String, Object?>{'msg': _marker}),
          ],
        });
        addTearDown(gotrue.close);
        final f = _leftOf(
          await _repo(store, backend: backend).updatePassword('New#12345'),
        );
        expect(f.message, 'auth.account_update_failed');
        expect(f.code, AuthErrorCode.accountUpdateFailed);
        expect(f.message, isNot(contains(_marker)));
      },
    );
  });

  group('signOutServer  best-effort token-in-hand server revoke', () {
    test('real token → POST /auth/v1/logout carries the handed Bearer token '
        '(storage never touched)', () async {
      final store = SecureStorageService(_Memory());
      final (_, backend, gotrue) = await _backend({
        'POST /auth/v1/logout': [(200, <String, Object?>{})],
      });
      addTearDown(gotrue.close);
      await _repo(store, backend: backend).signOutServer(token: 'jwt-live');
      final req = gotrue.requests.single;
      expect(req.method, 'POST');
      expect(req.path, '/auth/v1/logout');
      expect(req.authorization, 'Bearer jwt-live');
    });

    test('demo_jwt_ token (not a JWT) → no revoke request', () async {
      final store = SecureStorageService(_Memory());
      final (_, backend, gotrue) = await _backend({});
      addTearDown(gotrue.close);
      await _repo(store, backend: backend).signOutServer(token: 'demo_jwt_123');
      expect(gotrue.requests, isEmpty);
    });

    test('null / empty token → no revoke request', () async {
      final store = SecureStorageService(_Memory());
      final (_, backend, gotrue) = await _backend({});
      addTearDown(gotrue.close);
      await _repo(store, backend: backend).signOutServer();
      await _repo(store, backend: backend).signOutServer(token: '');
      expect(gotrue.requests, isEmpty);
    });

    test('backend null (demo build) → completes without throwing', () async {
      final store = SecureStorageService(_Memory());
      await _repo(store).signOutServer(token: 'jwt-live');
    });

    test(
      'revoke request fails (500) → swallowed (best-effort by contract)',
      () async {
        final store = SecureStorageService(_Memory());
        final (_, backend, gotrue) = await _backend({
          'POST /auth/v1/logout': [
            (500, <String, Object?>{'msg': _marker}),
          ],
        });
        addTearDown(gotrue.close);
        await _repo(store, backend: backend).signOutServer(token: 'jwt-live');
        expect(gotrue.requests, hasLength(1));
      },
    );
  });

  group('AuthCubit.logout integration (ACCOUNT-FULL)', () {
    test(
      'logout: token read BEFORE the wipe → POST /auth/v1/logout with '
      'Bearer jwt-logout; store cleared + state == initial (flush)',
      () async {
        final store = await _sessionStore('jwt-logout');
        final (_, backend, gotrue) = await _backend({
          'POST /auth/v1/logout': [(200, <String, Object?>{})],
        });
        addTearDown(gotrue.close);
        final cubit = AuthCubit(_repo(store, backend: backend), store);
        await cubit.logout();
        // Fire-and-forget flush proof: under runner load the revoke chain
        // may need several event-loop turns to land its HTTP call; poll on
        // the REAL clock (plain test, real async zone) until the request
        // arrives, bounded by a 5s deadline. Expiry falls through  `.single`
        // then throws and a genuine contract break still fails loudly.
        final flushDeadline = DateTime.now().add(const Duration(seconds: 5));
        while (gotrue.requests.isEmpty &&
            DateTime.now().isBefore(flushDeadline)) {
          await pumpEventQueue();
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        // FULL CONTRACT (fixed): the token was read BEFORE the clear and
        // handed to the revoke  the server-side revoke now actually fires.
        final req = gotrue.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/auth/v1/logout');
        expect(req.authorization, 'Bearer jwt-logout');
        // Local wipe still byte-identical.
        expect(await store.token(), isNull);
        expect(await store.isSupabaseSession(), isFalse);
        expect(cubit.state, const AuthState());
        await cubit.close();
      },
    );
  });
}
