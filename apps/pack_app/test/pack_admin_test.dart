import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:go_router/go_router.dart';
import 'package:pack_app/features/admin/data/pack_admin_auth.dart';
import 'package:pack_app/features/admin/data/pack_admin_repository.dart';
import 'package:pack_app/features/admin/presentation/admin_quotes_screen.dart';

const _seedRow = {
  'reference': 'PK-2026-10001',
  'product': 'flexible-rolls',
  'layers': '2',
  'shape': 'stand-up',
  'size': '250g',
  'material': 'foil-barrier',
  'finish': 'matte',
  'extras': ['zipper', 'hang-hole'],
  'quantity': '10000',
  'first_name': 'أحمد',
  'last_name': 'سيد',
  'company': 'شركة النيل',
  'country': 'مصر',
  'email': 'ahmed@nile.com',
  'phone': '0100996057',
  'notes': 'عايز عرض مع الطباعة',
  'created_at': 1790700000000,
};

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

PackAdminRepository _repo(Dio dio) =>
    PackAdminRepository(dio: dio, tokenProvider: () async => 'test-jwt');

/// In-memory auth double — no platform channels, no network.
class FakePackAdminAuth implements PackAdminAuth {
  bool signedIn;
  bool loginThrows;
  int signOuts = 0;

  FakePackAdminAuth({this.signedIn = false, this.loginThrows = false});

  @override
  Future<bool> restore() async => signedIn;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (loginThrows) {
      // Same typed code the production boundary throws for a 400/401/422.
      throw const PackAdminAuthException(
        PackAdminAuthErrorCode.invalidCredentials,
      );
    }
    signedIn = true;
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
    signOuts++;
  }

  @override
  Future<String?> accessToken() async => signedIn ? 'fake-jwt' : null;
}

/// Secure storage double — the real one hits platform channels in tests.
class MemoryStorage extends SecureStorageService {
  String? refresh;
  bool cleared = false;

  MemoryStorage() : super(null);

  @override
  Future<bool> isSupabaseSession() async => !cleared;

  @override
  Future<String?> refreshToken() async => cleared ? null : refresh;

  @override
  Future<void> saveSupabaseSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    cleared = true;
    refresh = null;
  }
}

const _sessionBody = {
  'access_token': 'new-access',
  'refresh_token': 'new-refresh',
  'user': {'id': 'user-1', 'email': 'admin@adawy.test'},
  'expires_in': 3600,
};

void main() {
  group('PackAdminRepository (PostgREST + user JWT)', () {
    test('missing token becomes PackAdminUnauthorized', () {
      final (dio, _) = _mockedHttp();
      final repo = PackAdminRepository(
        dio: dio,
        tokenProvider: () async => null,
      );
      expect(() => repo.fetchQuotes(), throwsA(isA<PackAdminUnauthorized>()));
    });

    test('401 becomes PackAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(401, {'message': 'unauthorized'}),
      );
      expect(
        () => _repo(dio).fetchQuotes(),
        throwsA(isA<PackAdminUnauthorized>()),
      );
    });

    test('403 becomes PackAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(403, {'message': 'forbidden'}),
      );
      expect(
        () => _repo(dio).fetchQuotes(),
        throwsA(isA<PackAdminUnauthorized>()),
      );
    });

    test('parses the quotes array', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      final quotes = await _repo(dio).fetchQuotes();
      expect(quotes, hasLength(1));
      final q = quotes.single;
      expect(q.reference, 'PK-2026-10001');
      expect(q.fullName, 'أحمد سيد');
      expect(q.extras, ['zipper', 'hang-hole']);
      expect(q.createdAt, 1790700000000);
    });

    test('empty array passes through', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, []));
      expect(await _repo(dio).fetchQuotes(), isEmpty);
    });

    test('non-array body throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, {'foo': 1}));
      expect(() => _repo(dio).fetchQuotes(), throwsA(isA<FormatException>()));
    });
  });

  group('SupabasePackAdminAuth', () {
    (Dio, DioAdapter) mockAuth() {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co'));
      return (dio, DioAdapter(dio: dio));
    }

    /// The auth client POSTs an absolute url with the grant embedded in the
    /// path's query string, which Dio does NOT split into queryParameters —
    /// so pin the grant via the POST body (partial map match), not the query.
    void mockTokenGrant(
      DioAdapter adapter,
      Map<String, Object> body,
      int code,
      Object reply,
    ) {
      adapter.onPost(
        // Absolute url => RequestOptions.path holds the full URL.
        RegExp('/auth/v1/token'),
        (server) => server.reply(code, reply),
        data: body,
      );
    }

    SupabaseAuthClient client(Dio dio) => SupabaseAuthClient(
      dio: dio,
      supabaseUrl: 'https://test.supabase.co',
      anonKey: 'test-anon-key',
    );

    test('signIn adopts the session', () async {
      final (dio, adapter) = mockAuth();
      mockTokenGrant(
        adapter,
        {'grant_type': 'password', 'email': 'a@b.c', 'password': 'pw'},
        200,
        _sessionBody,
      );
      final storage = MemoryStorage();
      final auth = SupabasePackAdminAuth(
        authClient: client(dio),
        storage: storage,
      );
      await auth.signIn(email: 'a@b.c', password: 'pw');
      expect(await auth.accessToken(), 'new-access');
      expect(storage.refresh, 'new-refresh');
    });

    test('bad credentials map to the typed invalidCredentials code', () async {
      final (dio, adapter) = mockAuth();
      mockTokenGrant(
        adapter,
        {'grant_type': 'password', 'email': 'a@b.c', 'password': 'wrong'},
        400,
        {
          'error': 'invalid_grant',
          'error_description': 'Invalid login credentials',
        },
      );
      final auth = SupabasePackAdminAuth(
        authClient: client(dio),
        storage: MemoryStorage(),
      );
      // TASK T3: the GoTrue detail text never escapes the boundary — the
      // caller gets a typed code to localize.
      await expectLater(
        () => auth.signIn(email: 'a@b.c', password: 'wrong'),
        throwsA(
          isA<PackAdminAuthException>().having(
            (e) => e.code,
            'code',
            PackAdminAuthErrorCode.invalidCredentials,
          ),
        ),
      );
      expect(await auth.accessToken(), isNull);
    });

    test('server trouble maps to the typed networkFallback code', () async {
      final (dio, adapter) = mockAuth();
      mockTokenGrant(
        adapter,
        {'grant_type': 'password', 'email': 'a@b.c', 'password': 'pw'},
        503,
        {'error': 'service_unavailable'},
      );
      final auth = SupabasePackAdminAuth(
        authClient: client(dio),
        storage: MemoryStorage(),
      );
      await expectLater(
        () => auth.signIn(email: 'a@b.c', password: 'pw'),
        throwsA(
          isA<PackAdminAuthException>().having(
            (e) => e.code,
            'code',
            PackAdminAuthErrorCode.networkFallback,
          ),
        ),
      );
    });

    test('restore refreshes from the stored token', () async {
      final (dio, adapter) = mockAuth();
      mockTokenGrant(
        adapter,
        {'grant_type': 'refresh_token', 'refresh_token': 'stored-refresh'},
        200,
        _sessionBody,
      );
      final storage = MemoryStorage()..refresh = 'stored-refresh';
      final auth = SupabasePackAdminAuth(
        authClient: client(dio),
        storage: storage,
      );
      expect(await auth.restore(), isTrue);
      expect(await auth.accessToken(), 'new-access');
    });

    test('restore fails closed and wipes on revoked refresh', () async {
      final (dio, adapter) = mockAuth();
      mockTokenGrant(
        adapter,
        {'grant_type': 'refresh_token', 'refresh_token': 'dead-refresh'},
        400,
        {
          'error': 'invalid_grant',
          'error_description': 'Invalid Refresh Token',
        },
      );
      final storage = MemoryStorage()..refresh = 'dead-refresh';
      final auth = SupabasePackAdminAuth(
        authClient: client(dio),
        storage: storage,
      );
      expect(await auth.restore(), isFalse);
      expect(await auth.accessToken(), isNull);
      expect(storage.cleared, isTrue);
    });

    test('signOut clears the session', () async {
      final (dio, adapter) = mockAuth();
      mockTokenGrant(
        adapter,
        {'grant_type': 'password', 'email': 'a@b.c', 'password': 'pw'},
        200,
        _sessionBody,
      );
      adapter.onPost(
        RegExp('/auth/v1/logout'),
        (server) => server.reply(204, null),
        data: Matchers.any,
      );
      final storage = MemoryStorage();
      final auth = SupabasePackAdminAuth(
        authClient: client(dio),
        storage: storage,
      );
      await auth.signIn(email: 'a@b.c', password: 'pw');
      await auth.signOut();
      expect(await auth.accessToken(), isNull);
      expect(storage.cleared, isTrue);
    });
  });

  group('AdminQuotesScreen (widget)', () {
    Future<void> pumpAdmin(
      WidgetTester tester,
      PackAdminRepository repo,
      PackAdminAuth auth,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/admin',
        routes: [
          GoRoute(
            path: '/admin',
            builder: (_, _) => AdminQuotesScreen(repo: repo, auth: auth),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> signInForm(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField).first, 'admin@adawy.test');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField).last, 'secret');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(FilledButton));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('login form signs in and shows the list', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      await pumpAdmin(tester, _repo(dio), FakePackAdminAuth());
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      await signInForm(tester);
      expect(find.text('PK-2026-10001'), findsOneWidget);
      expect(find.text('أحمد سيد'), findsOneWidget);
    });

    testWidgets('bad credentials surface the localized error', (tester) async {
      final (dio, _) = _mockedHttp();
      final auth = FakePackAdminAuth(loginThrows: true);
      await pumpAdmin(tester, _repo(dio), auth);
      await signInForm(tester);
      // TASK T3: the raw GoTrue text is gone — the typed code localizes.
      expect(
        find.text('البريد الإلكتروني أو كلمة السر غلط — حاول تاني'),
        findsOneWidget,
      );
    });

    testWidgets('restored session skips the login form', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      await pumpAdmin(tester, _repo(dio), FakePackAdminAuth(signedIn: true));
      expect(find.text('تسجيل الدخول'), findsNothing);
      expect(find.text('PK-2026-10001'), findsOneWidget);
    });

    testWidgets('sign-out returns to the login form', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      final auth = FakePackAdminAuth(signedIn: true);
      await pumpAdmin(tester, _repo(dio), auth);
      expect(find.text('PK-2026-10001'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.logout_rounded));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(auth.signOuts, 1);
    });

    // Bounded scroll: drag the sheet up until [finder] is BUILT AND TAPPABLE
    // (evaluate alone matches cacheExtent widgets that sit off-screen).
    // scrollUntilVisible is avoided — it loops unbounded when the finder
    // can never appear (a hang without output in a test run).
    Future<void> dragUntilFound(WidgetTester tester, Finder finder) async {
      for (var i = 0; i < 6; i++) {
        if (finder.hitTestable().evaluate().isNotEmpty) return;
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
        await tester.pump(const Duration(milliseconds: 100));
      }
      fail('finder never became tappable: $finder');
    }

    testWidgets('tap opens full details', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      await pumpAdmin(tester, _repo(dio), FakePackAdminAuth());
      await signInForm(tester);

      expect(find.text('PK-2026-10001'), findsOneWidget);
      await tester.tap(find.text('PK-2026-10001'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 200));

      // Full spec + contact rows in the detail sheet. The sheet ListView is
      // lazy — scroll to the lower rows before asserting/tapping them.
      expect(find.text('تفاصيل الطلب'), findsOneWidget);
      expect(find.text('stand-up'), findsOneWidget);
      expect(find.text('zipper, hang-hole'), findsOneWidget);
      await dragUntilFound(tester, find.text('0100996057'));
      expect(find.text('0100996057'), findsOneWidget);

      // Copy actions write to the clipboard. Clipboard.getData hangs in
      // flutter_tester (unhandled platform channel) — capture setData with a
      // mock handler instead.
      await dragUntilFound(tester, find.text('نسخ الرقم'));
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.tap(find.text('نسخ الرقم'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(copied, '0100996057');
      expect(find.text('تم النسخ'), findsOneWidget);
    });

    testWidgets('empty list shows the empty state', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, []));
      await pumpAdmin(tester, _repo(dio), FakePackAdminAuth());
      await signInForm(tester);
      expect(find.text('مفيش طلبات لسه'), findsOneWidget);
    });
  });
}
