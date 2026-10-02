import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:pack_app/features/admin/contact/contact_admin_repository.dart';
import 'package:pack_app/features/admin/data/pack_admin_auth.dart';
import 'package:pack_app/features/admin/data/pack_admin_repository.dart';
import 'package:pack_app/features/admin/presentation/admin_quotes_screen.dart';

const _quoteSeed = {
  'reference': 'PK-2026-10001',
  'first_name': 'أحمد',
  'last_name': 'سيد',
  'created_at': 1790700000000,
};

const _contactSeeds = [
  {
    'ref': 'CT-2026-10001',
    'name': 'منى كمال',
    'email': 'mona@nile.com',
    'phone': '01112223334',
    'message': 'عايزة أعرف أسعار الأكياس المطبوعة',
    'created_at': 1790700000000,
  },
  {
    'ref': 'CT-2026-10002',
    'name': 'كريم فؤاد',
    'email': 'karim@fouad.com',
    'phone': '01234567890',
    'message': 'استفسار عن التوصيل',
    'created_at': 1790800000000,
  },
  {
    'ref': 'CT-2026-10003',
    'name': 'سارة محمود',
    'email': 'sara@maadi.com',
    'phone': '01098765432',
    'message': 'الحد الأدنى للكمية كام؟',
    'created_at': 1790900000000,
  },
];

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

PackAdminRepository _quotesRepo(Dio dio) =>
    PackAdminRepository(dio: dio, tokenProvider: () async => 'test-jwt');

ContactAdminRepository _contactRepo(Dio dio) =>
    ContactAdminRepository(dio: dio, tokenProvider: () async => 'test-jwt');

/// In-memory auth double — no platform channels, no network.
class FakePackAdminAuth implements PackAdminAuth {
  bool signedIn;
  int signOuts = 0;

  FakePackAdminAuth({this.signedIn = false});

  @override
  Future<bool> restore() async => signedIn;

  @override
  Future<void> signIn({required String email, required String password}) async {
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

void main() {
  group('ContactAdminRepository (PostgREST + user JWT)', () {
    test('missing token becomes ContactAdminUnauthorized', () {
      final (dio, _) = _mockedHttp();
      final repo = ContactAdminRepository(
        dio: dio,
        tokenProvider: () async => null,
      );
      expect(
        () => repo.fetchMessages(),
        throwsA(isA<ContactAdminUnauthorized>()),
      );
    });

    test('401 becomes ContactAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(401, {'message': 'unauthorized'}),
      );
      expect(
        () => _contactRepo(dio).fetchMessages(),
        throwsA(isA<ContactAdminUnauthorized>()),
      );
    });

    test('403 becomes ContactAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(403, {'message': 'forbidden'}),
      );
      expect(
        () => _contactRepo(dio).fetchMessages(),
        throwsA(isA<ContactAdminUnauthorized>()),
      );
    });

    test('parses the messages array', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, [_contactSeeds.first]),
      );
      final messages = await _contactRepo(dio).fetchMessages();
      expect(messages, hasLength(1));
      final m = messages.single;
      expect(m.ref, 'CT-2026-10001');
      expect(m.name, 'منى كمال');
      expect(m.email, 'mona@nile.com');
      expect(m.phone, '01112223334');
      expect(m.message, 'عايزة أعرف أسعار الأكياس المطبوعة');
      expect(m.createdAt, 1790700000000);
    });

    test('defensive row parsing: ISO date and null cells', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, [
          {
            'ref': 'CT-2026-10002',
            'name': 'كريم فؤاد',
            'email': 'karim@fouad.com',
            'phone': '01234567890',
            'message': null,
            'created_at': '2026-10-01T12:00:00Z',
          },
        ]),
      );
      final messages = await _contactRepo(dio).fetchMessages();
      final m = messages.single;
      expect(m.message, '');
      expect(m.createdAt, DateTime.utc(2026, 10, 1, 12).millisecondsSinceEpoch);
    });

    test('empty array passes through', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, []),
      );
      expect(await _contactRepo(dio).fetchMessages(), isEmpty);
    });

    test('non-array body throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, {'foo': 1}),
      );
      expect(
        () => _contactRepo(dio).fetchMessages(),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('AdminQuotesScreen contact section (widget)', () {
    Future<void> pumpAdmin(
      WidgetTester tester, {
      required DioAdapter adapter,
      FakePackAdminAuth? auth,
      Size? physicalSize,
      double devicePixelRatio = 3.0,
    }) async {
      tester.view.physicalSize = physicalSize ?? const Size(1170, 2532);
      tester.view.devicePixelRatio = devicePixelRatio;
      addTearDown(tester.view.reset);
      final quotesDio = Dio(
        BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'),
      )..httpClientAdapter = adapter;
      final contactDio = Dio(
        BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'),
      )..httpClientAdapter = adapter;
      final router = GoRouter(
        initialLocation: '/admin',
        routes: [
          GoRoute(
            path: '/admin',
            builder: (_, _) => AdminQuotesScreen(
              repo: _quotesRepo(quotesDio),
              auth: auth ?? FakePackAdminAuth(signedIn: true),
              contactRepo: _contactRepo(contactDio),
            ),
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

    Future<void> openMessages(WidgetTester tester) async {
      await tester.tap(find.text('الرسايل'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets(
      'messages tab lists every row (count assert on a tall viewport)',
      (tester) async {
        final (dio, adapter) = _mockedHttp();
        adapter.onGet(
          '/pack_quotes',
          (server) => server.reply(200, [_quoteSeed]),
        );
        adapter.onGet(
          '/pack_contact_messages',
          (server) => server.reply(200, _contactSeeds),
        );
        // Tall viewport (physical 1170x6300 @ dpr 3 = 390x2100 logical —
        // mobile width, tall height) so the lazy ListView builds every card
        // before the count asserts.
        await pumpAdmin(
          tester,
          adapter: adapter,
          physicalSize: const Size(1170, 6300),
          devicePixelRatio: 3.0,
        );
        // Default tab stays the quotes console.
        expect(find.text('PK-2026-10001'), findsOneWidget);
        expect(find.text('CT-2026-10001'), findsNothing);

        await openMessages(tester);
        expect(find.text('PK-2026-10001'), findsNothing);
        expect(find.text('CT-2026-10001'), findsOneWidget);
        expect(find.text('CT-2026-10002'), findsOneWidget);
        expect(find.text('CT-2026-10003'), findsOneWidget);
      },
    );

    testWidgets('tap opens the message details sheet with copy actions', (
      tester,
    ) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteSeed]),
      );
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, _contactSeeds),
      );
      await pumpAdmin(tester, adapter: adapter);
      await openMessages(tester);

      expect(find.text('CT-2026-10001'), findsOneWidget);
      await tester.tap(find.text('CT-2026-10001'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 200));

      // The sheet ListView is lazy — scroll to the lower rows before
      // asserting/tapping them. The list stays mounted BEHIND the sheet:
      // ref/name also match there (2), sheet-only strings match once.
      expect(find.text('تفاصيل الرسالة'), findsOneWidget);
      expect(find.text('منى كمال'), findsNWidgets(2));
      expect(find.text('mona@nile.com'), findsOneWidget);

      Future<void> dragUntilFound(Finder finder) async {
        for (var i = 0; i < 6; i++) {
          if (finder.hitTestable().evaluate().isNotEmpty) return;
          await tester.drag(
            find.byType(Scrollable).last,
            const Offset(0, -200),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        fail('finder never became tappable: $finder');
      }

      await dragUntilFound(find.text('عايزة أعرف أسعار الأكياس المطبوعة'));
      expect(find.text('عايزة أعرف أسعار الأكياس المطبوعة'), findsOneWidget);

      // Copy actions write to the clipboard — capture setData with a mock
      // handler (Clipboard.getData hangs in flutter_tester).
      await dragUntilFound(find.text('نسخ الرقم'));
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
      expect(copied, '01112223334');
      expect(find.text('تم النسخ'), findsOneWidget);
    });

    testWidgets('401 on messages returns to the login form', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteSeed]),
      );
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(401, {'message': 'jwt expired'}),
      );
      final auth = FakePackAdminAuth(signedIn: true);
      await pumpAdmin(tester, adapter: adapter, auth: auth);
      expect(find.text('PK-2026-10001'), findsOneWidget);
      await openMessages(tester);
      // Dead session — same contract as a quotes 401: sign out + login form.
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.text('PK-2026-10001'), findsNothing);
      expect(auth.signOuts, 1);
    });

    testWidgets('empty messages shows the empty state', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteSeed]),
      );
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, []),
      );
      await pumpAdmin(tester, adapter: adapter);
      await openMessages(tester);
      expect(find.text('مفيش رسايل لسه'), findsOneWidget);
    });

    testWidgets('desktop: list + live details side panel', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteSeed]),
      );
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, _contactSeeds),
      );
      await pumpAdmin(
        tester,
        adapter: adapter,
        physicalSize: const Size(3000, 2800),
        devicePixelRatio: 1.4, // ~2142x2000 logical → desktop band
      );
      await openMessages(tester);
      // First message is selected by default: its ref shows in the list AND
      // the side panel; the sheet route is never opened on wide windows.
      expect(find.text('CT-2026-10001'), findsNWidgets(2));
      expect(find.text('mona@nile.com'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });
}
