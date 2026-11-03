import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/account/presentation/cubit/passkeys_cubit.dart';
import 'package:shop_app/features/account/presentation/pages/account_page.dart';
import 'package:shop_app/features/account/presentation/pages/passkeys_page.dart';
import 'package:shop_app/injection.dart';

import 'notifications_test_support.dart'
    show pumpUntil, silentCubitWithOwnDb, silentSyncCubit, strTest;

/// ACCOUNT-FULL (Task D, 2026-10-07): the account hub + passkeys
/// management page coverage. Harness mirrors shop_nav_shell_test.dart:
/// the REAL pages over fakes registered in `sl`, the session read through
/// the [AccountPage.sessionReader] seam, the bell/banner cubits the same
/// silent harness shapes the frozen suites use.
///
/// SEAM DISCIPLINE (matches the auth package's account tests): the account
/// surface (`getUser`/`passkeyList`/…) are EXTENSION members  statically
/// dispatched, NOT subclass-overridable  so the repository under test is a
/// REAL [AuthRepository] whose [SupabaseAuthClient] rides a hand-rolled
/// scripted [HttpClientAdapter]. Zero platform channels.

/// Shared localization delegates for both hosts.
const _delegates = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

/// Scripted transport: records every request; each route key
/// (`'METHOD /path'`) carries a queue of (status, body)  the LAST entry
/// repeats, so the post-action list re-read can be scripted to change.
class _ScriptedAdapter implements HttpClientAdapter {
  final List<
    ({String method, String url, Map<String, Object?> headers, Object? body})
  >
  requests = [];
  final Map<String, List<(int, Object?)>> routes;

  _ScriptedAdapter(this.routes);

  (int, Object?) _next(String key) {
    final queue = routes[key];
    if (queue == null || queue.isEmpty) return (200, <String, Object?>{});
    if (queue.length == 1) return queue.single;
    return queue.removeAt(0);
  }

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add((
      method: options.method,
      url: options.uri.toString(),
      headers: options.headers.map((k, v) => MapEntry(k.toLowerCase(), v)),
      body: options.data,
    ));
    final (status, body) = _next('${options.method} ${options.uri.path}');
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

/// Storage fake over the [SecureStorageService] seam (the facade, not the
/// plugin  shop_app carries no flutter_secure_storage dependency of its
/// own). Records what the hub's flows actually do to it.
class _FakeStore extends SecureStorageService {
  String? storedToken;
  String? kind;
  bool cleared = false;

  @override
  Future<String?> token() async => storedToken;

  @override
  Future<bool> isSupabaseSession() async => kind == 'supabase';

  @override
  Future<void> saveSupabaseSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    storedToken = accessToken;
    kind = 'supabase';
  }

  @override
  Future<void> clear() async {
    cleared = true;
    storedToken = null;
    kind = null;
  }
}

const _testConfig = AuthConfig(demoEmail: '', demoPassword: '', demoOtp: '');

/// One test's composition: scripted backend + storage + REAL repository.
class _Harness {
  final _ScriptedAdapter adapter;
  final SupabaseAuthClient backend;
  final _FakeStore store;
  late final AuthRepository repo;

  _Harness._(this.adapter, this.backend, this.store) {
    repo = AuthRepository(store, _testConfig, null, backend, null);
  }

  factory _Harness(Map<String, List<(int, Object?)>> routes) {
    final adapter = _ScriptedAdapter(routes);
    final dio = Dio()..httpClientAdapter = adapter;
    final backend = SupabaseAuthClient(
      dio: dio,
      supabaseUrl: 'https://test.supabase.co',
      anonKey: 'anon-test-key',
    );
    return _Harness._(adapter, backend, _FakeStore());
  }
}

/// Offline JWT shape (header.payload.signature) carrying an email claim —
/// the same technique shop_nav_shell_test.dart uses for the identity read.
String _jwtWithEmail(String email) {
  final payload = base64Url
      .encode(utf8.encode('{"email":"$email","sub":"u1"}'))
      .replaceAll('=', '');
  return 'h.$payload.s';
}

/// The user GET answer: display_name (chat convention) + member-since.
Map<String, Object?> _userJson(String email) => <String, Object?>{
  'id': 'user-1',
  'email': email,
  'user_metadata': {'display_name': 'مصطفى'},
  'created_at': '2026-01-05T10:00:00Z',
};

const _passkeyItem = <String, Object?>{
  'id': 'pk-1',
  'friendly_name': 'لابتوب',
  'created_at': '2026-01-02T03:04:05Z',
};

void main() {
  late AppDatabase db;
  late CompanyConfig supplies;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget hub({required ShopSessionReader sessionReader, AuthCubit? cubit}) =>
      MultiBlocProvider(
        providers: [
          // The AppBar bell + body SyncBanner harness patches (disclosed, same
          // pattern as the frozen nav-shell suite).
          BlocProvider.value(value: silentCubitWithOwnDb()),
          BlocProvider.value(value: silentSyncCubit(db, supplies)),
          if (cubit != null) BlocProvider.value(value: cubit),
        ],
        child: MaterialApp.router(
          // AdawyAppBar's auto-back reads context.canPop()  a GoRouter
          // ancestor is a hard requirement of the page (mirrors production).
          routerConfig: GoRouter(
            initialLocation: '/account',
            routes: [
              GoRoute(
                path: '/account',
                builder: (_, _) => AccountPage(sessionReader: sessionReader),
              ),
              GoRoute(
                path: '/login',
                builder: (_, _) => const Scaffold(body: Text('LOGIN-MARKER')),
              ),
            ],
          ),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: _delegates,
        ),
      );

  Widget passkeysHost(AuthRepository repo) => MultiBlocProvider(
    providers: [BlocProvider(create: (_) => PasskeysCubit(repo: repo)..load())],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/account/passkeys',
        routes: [
          GoRoute(
            path: '/account/passkeys',
            builder: (_, _) => const PasskeysPage(),
          ),
        ],
      ),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: _delegates,
    ),
  );

  group('AccountPage hub  identity header', () {
    testWidgets('signed-in + repository: display_name titles, email line + '
        'member-since render from GET /auth/v1/user', (t) async {
      final h = _Harness({
        'GET /auth/v1/user': [(200, _userJson('worker@adawy.com'))],
      });
      await h.store.saveSupabaseSession(
        accessToken: 'jwt-hub',
        refreshToken: 'r',
      );
      sl.registerSingleton<AuthRepository>(h.repo);
      await t.pumpWidget(
        hub(
          sessionReader: () async =>
              (supabase: true, token: _jwtWithEmail('worker@adawy.com')),
        ),
      );
      await pumpUntil(t, find.text('مصطفى'));
      expect(find.text('worker@adawy.com'), findsOneWidget);
      expect(find.textContaining(strTest('ar').memberSince), findsOneWidget);
      // The profile truth rode the stored token.
      expect(
        h.adapter.requests.single.headers['authorization'],
        'Bearer jwt-hub',
      );
    });

    testWidgets('absent repository (degradation map): email-only identity, NO '
        'passkey/management tiles, no crash', (t) async {
      // Nothing registered in sl  _tryRepo degrades to null.
      await t.pumpWidget(
        hub(
          sessionReader: () async =>
              (supabase: true, token: _jwtWithEmail('worker@adawy.com')),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('worker@adawy.com'), findsOneWidget);
      expect(find.textContaining(strTest('ar').memberSince), findsNothing);
      expect(find.text(strTest('ar').accountAddPasskey), findsNothing);
      expect(find.text(strTest('ar').myPasskeys), findsNothing);
      // REVIEW-FIX (F8): the repo-dependent tiles hide too  a repo-less
      // composition renders neither instead of tiles that always fail.
      expect(find.text(strTest('ar').editName), findsNothing);
      expect(find.text(strTest('ar').changePassword), findsNothing);
      // Sign-out stays VISIBLE (disclosed choice): it needs no repository
      //  the local sign-out speaks to the app-level AuthCubit (a missing
      // provider degrades to the page's silent no-op); the server revoke
      // is best-effort inside the repository itself.
      expect(find.text(strTest('ar').signOut), findsOneWidget);
    });
  });

  group('AccountPage hub  sign-out flow', () {
    testWidgets('confirm dialog renders title/body/cancel/action → confirm → '
        'AuthCubit.logout reached → hub flips to the signed-out posture', (
      t,
    ) async {
      final h = _Harness({
        'POST /auth/v1/logout': [(200, <String, Object?>{})],
      });
      await h.store.saveSupabaseSession(
        accessToken: 'jwt-hub',
        refreshToken: 'r',
      );
      sl.registerSingleton<AuthRepository>(h.repo);
      final cubit = AuthCubit(h.repo, h.store);
      await t.pumpWidget(
        hub(
          // The reader reads the REAL store so the post-logout re-read
          // flips this mounted hub without navigation.
          sessionReader: () async => (
            supabase: h.store.kind == 'supabase',
            token: h.store.storedToken,
          ),
          cubit: cubit,
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.text(strTest('ar').signOut));
      await t.pumpAndSettle();
      expect(find.text(strTest('ar').signOutConfirmTitle), findsOneWidget);
      expect(find.text(strTest('ar').signOutConfirmBody), findsOneWidget);
      expect(find.text(strTest('ar').cancel), findsOneWidget);
      expect(find.text(strTest('ar').signOutConfirmAction), findsOneWidget);

      await t.tap(find.text(strTest('ar').signOutConfirmAction));
      await t.pumpAndSettle();
      // logout() reached: gate state reset + store cleared + THIS hub
      // flipped to the login CTA. The fire-and-forget server revoke is
      // covered (and its race disclosed) in the auth package's
      // auth_account_repository_test.dart  not re-asserted here.
      expect(cubit.state.status, AuthStatus.initial);
      expect(h.store.storedToken, isNull);
      expect(h.store.cleared, isTrue);
      expect(find.text(strTest('ar').loginCta), findsOneWidget);
      await cubit.close();
    });
  });

  group('PasskeysPage  management surface', () {
    testWidgets('ready list renders names + lastUsed/neverUsed lines', (
      t,
    ) async {
      final h = _Harness({
        'GET /auth/v1/passkeys': [
          (
            200,
            <Object?>[
              _passkeyItem,
              <String, Object?>{
                'id': 'pk-2',
                'friendly_name': 'backup',
                'created_at': '2026-02-03T04:05:06Z',
                'last_used_at': '2026-03-04T05:06:07Z',
              },
            ],
          ),
        ],
      });
      await h.store.saveSupabaseSession(
        accessToken: 'jwt-pk',
        refreshToken: 'r',
      );
      await t.pumpWidget(passkeysHost(h.repo));
      await pumpUntil(t, find.text('لابتوب'));
      expect(find.text('backup'), findsOneWidget);
      expect(find.text(strTest('ar').passkeyNeverUsed), findsOneWidget);
      expect(
        find.textContaining(strTest('ar').passkeyLastUsed),
        findsOneWidget,
      );
    });

    testWidgets(
      'rename: dialog edits + saves → PATCH recorded with the trimmed name '
      '+ renamed snackbar',
      (t) async {
        final h = _Harness({
          'GET /auth/v1/passkeys': [
            (200, <Object?>[_passkeyItem]),
          ],
          'PATCH /auth/v1/passkeys/pk-1': [(200, <String, Object?>{})],
        });
        await h.store.saveSupabaseSession(
          accessToken: 'jwt-pk',
          refreshToken: 'r',
        );
        await t.pumpWidget(passkeysHost(h.repo));
        await pumpUntil(t, find.text('لابتوب'));

        await t.tap(find.byType(PopupMenuButton<String>).first);
        await t.pumpAndSettle();
        await t.tap(find.text(strTest('ar').passkeyRename));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '  جهاز جديد  ');
        // Stale-closure lesson: pump BEFORE tapping  the save CTA's
        // onPressed reads the controller's fresh value only after a frame.
        await t.pump();
        await t.tap(find.text(strTest('ar').passkeyRenameSave));
        await pumpUntil(t, find.text(strTest('ar').passkeyRenamed));

        final patch = h.adapter.requests
            .where((r) => r.method == 'PATCH')
            .toList();
        expect(patch, hasLength(1));
        expect(
          patch.single.url,
          'https://test.supabase.co/auth/v1/passkeys/pk-1',
        );
        expect(patch.single.body, {'friendly_name': 'جهاز جديد'});
      },
    );

    testWidgets(
      'delete of the LAST passkey: confirm carries the last-passkey warning '
      '→ confirm → DELETE recorded + deleted snackbar + empty state CTA',
      (t) async {
        final h = _Harness({
          // First read shows the passkey; the post-delete re-read is empty.
          'GET /auth/v1/passkeys': [
            (200, <Object?>[_passkeyItem]),
            (200, <Object?>[]),
          ],
          'DELETE /auth/v1/passkeys/pk-1': [(200, <String, Object?>{})],
        });
        await h.store.saveSupabaseSession(
          accessToken: 'jwt-pk',
          refreshToken: 'r',
        );
        await t.pumpWidget(passkeysHost(h.repo));
        await pumpUntil(t, find.text('لابتوب'));

        await t.tap(find.byType(PopupMenuButton<String>).first);
        await t.pumpAndSettle();
        await t.tap(find.text(strTest('ar').passkeyDelete));
        await t.pumpAndSettle();
        expect(
          find.text(strTest('ar').passkeyDeleteConfirmTitle),
          findsOneWidget,
        );
        expect(
          find.textContaining(strTest('ar').passkeyDeleteConfirmBody),
          findsOneWidget,
        );
        // The warning is CONCATENATED into the body Text ('body\n\nwarning')
        //  assert via textContaining, not find.text.
        expect(
          find.textContaining(strTest('ar').passkeyLastWarning),
          findsOneWidget,
        );

        await t.tap(find.text(strTest('ar').passkeyDelete));
        await pumpUntil(t, find.text(strTest('ar').passkeyDeleted));
        final delete = h.adapter.requests
            .where((r) => r.method == 'DELETE')
            .toList();
        expect(delete, hasLength(1));
        expect(
          delete.single.url,
          'https://test.supabase.co/auth/v1/passkeys/pk-1',
        );
        // The list re-read came back empty → the empty state renders with
        // its CTA (the house back label).
        expect(find.text(strTest('ar').back), findsOneWidget);
      },
    );

    testWidgets(
      'delete with 2 passkeys: NO last-passkey warning in the confirm',
      (t) async {
        final h = _Harness({
          'GET /auth/v1/passkeys': [
            (
              200,
              <Object?>[
                _passkeyItem,
                <String, Object?>{
                  'id': 'pk-2',
                  'friendly_name': 'backup',
                  'created_at': '2026-02-03T04:05:06Z',
                },
              ],
            ),
          ],
        });
        await h.store.saveSupabaseSession(
          accessToken: 'jwt-pk',
          refreshToken: 'r',
        );
        await t.pumpWidget(passkeysHost(h.repo));
        await pumpUntil(t, find.text('لابتوب'));

        await t.tap(find.byType(PopupMenuButton<String>).first);
        await t.pumpAndSettle();
        await t.tap(find.text(strTest('ar').passkeyDelete));
        await t.pumpAndSettle();
        expect(
          find.text(strTest('ar').passkeyDeleteConfirmTitle),
          findsOneWidget,
        );
        expect(
          find.textContaining(strTest('ar').passkeyLastWarning),
          findsNothing,
        );
      },
    );

    testWidgets('empty list → the empty state renders its CTA', (t) async {
      final h = _Harness({
        'GET /auth/v1/passkeys': [(200, <Object?>[])],
      });
      await h.store.saveSupabaseSession(
        accessToken: 'jwt-pk',
        refreshToken: 'r',
      );
      await t.pumpWidget(passkeysHost(h.repo));
      await pumpUntil(t, find.text(strTest('ar').back));
      expect(find.text(strTest('ar').myPasskeys), findsWidgets);
    });
  });
}
