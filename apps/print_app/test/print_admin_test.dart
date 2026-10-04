import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:print_app/features/admin/data/print_admin_auth.dart';
import 'package:print_app/features/admin/data/print_admin_repository.dart';
import 'package:print_app/features/admin/presentation/admin_quotes_screen.dart';

const _seedRow = {
  'reference': 'PT-2026-10001',
  'from_product': 'catalog-bags',
  'paper': 'kraft',
  'size': '30x40',
  'custom_size': '',
  'finish': 'matte',
  'quantity': '1000',
  'first_name': 'أحمد',
  'last_name': 'سيد',
  'company': 'شركة النيل',
  'email': 'ahmed@nile.com',
  'phone': '0100996057',
  'notes': 'عايز عرض للطباعة',
  'created_at': 1790700000000,
};

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

PrintAdminRepository _repo(Dio dio) =>
    PrintAdminRepository(dio: dio, tokenProvider: () async => 'test-jwt');

/// In-memory auth double — no platform channels, no network.
class FakePrintAdminAuth implements PrintAdminAuth {
  bool signedIn;
  bool loginThrows;
  int signOuts = 0;

  FakePrintAdminAuth({this.signedIn = false, this.loginThrows = false});

  @override
  Future<bool> restore() async => signedIn;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (loginThrows) {
      // Same typed code the production boundary throws for a 400/401/422.
      throw const PrintAdminAuthException(
        PrintAdminAuthErrorCode.invalidCredentials,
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
  group('PrintAdminRepository (PostgREST + user JWT)', () {
    test('missing token becomes PrintAdminUnauthorized', () {
      final (dio, _) = _mockedHttp();
      final repo = PrintAdminRepository(
        dio: dio,
        tokenProvider: () async => null,
      );
      expect(() => repo.fetchQuotes(), throwsA(isA<PrintAdminUnauthorized>()));
    });

    test('401 becomes PrintAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/print_quotes',
        (server) => server.reply(401, {'message': 'unauthorized'}),
      );
      expect(
        () => _repo(dio).fetchQuotes(),
        throwsA(isA<PrintAdminUnauthorized>()),
      );
    });

    test('403 becomes PrintAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/print_quotes',
        (server) => server.reply(403, {'message': 'forbidden'}),
      );
      expect(
        () => _repo(dio).fetchQuotes(),
        throwsA(isA<PrintAdminUnauthorized>()),
      );
    });

    test('parses the quotes array (payload contract v1 fields)', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/print_quotes', (server) => server.reply(200, [_seedRow]));
      final quotes = await _repo(dio).fetchQuotes();
      expect(quotes, hasLength(1));
      final q = quotes.single;
      expect(q.reference, 'PT-2026-10001');
      expect(q.fullName, 'أحمد سيد');
      expect(q.fromProduct, 'catalog-bags');
      expect(q.paper, 'kraft');
      expect(q.size, '30x40');
      expect(q.customSize, isEmpty);
      expect(q.finish, 'matte');
      expect(q.quantity, '1000');
      expect(q.createdAt, 1790700000000);
    });

    test('ISO-8601 created_at normalizes to epoch ms', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/print_quotes',
        (server) => server.reply(200, [
          {..._seedRow, 'created_at': '2026-10-04T09:00:00Z'},
        ]),
      );
      final quotes = await _repo(dio).fetchQuotes();
      expect(
        quotes.single.createdAt,
        DateTime.utc(2026, 10, 4, 9).millisecondsSinceEpoch,
      );
    });

    test('empty array passes through', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/print_quotes', (server) => server.reply(200, []));
      expect(await _repo(dio).fetchQuotes(), isEmpty);
    });

    test('non-array body throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/print_quotes', (server) => server.reply(200, {'foo': 1}));
      expect(() => _repo(dio).fetchQuotes(), throwsA(isA<FormatException>()));
    });

    test('all-null row normalizes defensively (never throws)', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/print_quotes',
        (server) => server.reply(200, [
          {
            'reference': null,
            'from_product': null,
            'paper': null,
            'size': null,
            'custom_size': null,
            'finish': null,
            'quantity': null,
            'first_name': null,
            'last_name': null,
            'company': null,
            'email': null,
            'phone': null,
            'notes': null,
            'created_at': <int>[],
          },
        ]),
      );
      final quotes = await _repo(dio).fetchQuotes();
      final q = quotes.single;
      expect(q.reference, isEmpty);
      expect(q.fullName, isEmpty);
      expect(q.createdAt, 0);
    });
  });

  group('SupabasePrintAdminAuth', () {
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
      final auth = SupabasePrintAdminAuth(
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
      final auth = SupabasePrintAdminAuth(
        authClient: client(dio),
        storage: MemoryStorage(),
      );
      // TASK T3: the GoTrue detail text never escapes the boundary — the
      // caller gets a typed code to localize.
      await expectLater(
        () => auth.signIn(email: 'a@b.c', password: 'wrong'),
        throwsA(
          isA<PrintAdminAuthException>().having(
            (e) => e.code,
            'code',
            PrintAdminAuthErrorCode.invalidCredentials,
          ),
        ),
      );
      expect(await auth.accessToken(), isNull);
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
      final auth = SupabasePrintAdminAuth(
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
      final auth = SupabasePrintAdminAuth(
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
      final auth = SupabasePrintAdminAuth(
        authClient: client(dio),
        storage: storage,
      );
      await auth.signIn(email: 'a@b.c', password: 'pw');
      await auth.signOut();
      expect(await auth.accessToken(), isNull);
      expect(storage.cleared, isTrue);
    });
  });

  group('PrintAdminQuotesScreen (widget)', () {
    Future<void> pumpAdmin(
      WidgetTester tester,
      PrintAdminRepository repo,
      PrintAdminAuth auth,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/admin',
        routes: [
          GoRoute(
            path: '/admin',
            builder: (_, _) => PrintAdminQuotesScreen(repo: repo, auth: auth),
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
      adapter.onGet('/print_quotes', (server) => server.reply(200, [_seedRow]));
      await pumpAdmin(tester, _repo(dio), FakePrintAdminAuth());
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      await signInForm(tester);
      expect(find.text('PT-2026-10001'), findsOneWidget);
      expect(find.text('أحمد سيد'), findsOneWidget);
    });

    testWidgets('bad credentials surface the localized error', (tester) async {
      final (dio, _) = _mockedHttp();
      final auth = FakePrintAdminAuth(loginThrows: true);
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
      adapter.onGet('/print_quotes', (server) => server.reply(200, [_seedRow]));
      await pumpAdmin(tester, _repo(dio), FakePrintAdminAuth(signedIn: true));
      expect(find.text('تسجيل الدخول'), findsNothing);
      expect(find.text('PT-2026-10001'), findsOneWidget);
    });

    testWidgets('sign-out returns to the login form', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/print_quotes', (server) => server.reply(200, [_seedRow]));
      final auth = FakePrintAdminAuth(signedIn: true);
      await pumpAdmin(tester, _repo(dio), auth);
      expect(find.text('PT-2026-10001'), findsOneWidget);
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
      adapter.onGet('/print_quotes', (server) => server.reply(200, [_seedRow]));
      await pumpAdmin(tester, _repo(dio), FakePrintAdminAuth());
      await signInForm(tester);

      expect(find.text('PT-2026-10001'), findsOneWidget);
      await tester.tap(find.text('PT-2026-10001'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 200));

      // Full spec + contact rows in the detail sheet. The sheet ListView is
      // lazy — scroll to the lower rows before asserting/tapping them.
      expect(find.text('تفاصيل الطلب'), findsOneWidget);
      expect(find.text('kraft'), findsOneWidget);
      expect(find.text('30x40'), findsOneWidget);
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
      adapter.onGet('/print_quotes', (server) => server.reply(200, []));
      await pumpAdmin(tester, _repo(dio), FakePrintAdminAuth());
      await signInForm(tester);
      expect(find.text('مفيش طلبات لسه'), findsOneWidget);
    });
  });
}
