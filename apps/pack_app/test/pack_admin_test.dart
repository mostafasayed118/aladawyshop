import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:go_router/go_router.dart';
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
  final dio = Dio(BaseOptions(baseUrl: 'https://test.functions/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

void main() {
  group('PackAdminRepository', () {
    test('401 becomes PackAdminUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(401, {'error': 'unauthorized'}));
      final repo = PackAdminRepository(dio: dio);
      expect(
        () => repo.fetchQuotes(pin: '0000'),
        throwsA(isA<PackAdminUnauthorized>()),
      );
    });

    test('parses the quotes list', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(200, {'quotes': [_seedRow]}));
      final repo = PackAdminRepository(dio: dio);
      final quotes = await repo.fetchQuotes(pin: '1971');
      expect(quotes, hasLength(1));
      final q = quotes.single;
      expect(q.reference, 'PK-2026-10001');
      expect(q.fullName, 'أحمد سيد');
      expect(q.extras, ['zipper', 'hang-hole']);
      expect(q.createdAt, 1790700000000);
    });

    test('empty list passes through', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(200, {'quotes': []}));
      final repo = PackAdminRepository(dio: dio);
      expect(await repo.fetchQuotes(pin: '1971'), isEmpty);
    });

    test('malformed body throws', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(200, {'foo': 1}));
      final repo = PackAdminRepository(dio: dio);
      expect(() => repo.fetchQuotes(pin: '1971'), throwsA(isA<FormatException>()));
    });
  });

  group('AdminQuotesScreen (widget)', () {
    Future<void> pumpAdmin(WidgetTester tester, PackAdminRepository repo) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/admin',
        routes: [
          GoRoute(
            path: '/admin',
            builder: (_, _) => AdminQuotesScreen(repo: repo),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }
    testWidgets('wrong PIN surfaces the error', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(401, {'error': 'unauthorized'}));
      await pumpAdmin(tester, PackAdminRepository(dio: dio));
      await tester.enterText(find.byType(TextField), '0000');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(FilledButton));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('رمز غير صحيح'), findsOneWidget);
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

    testWidgets('correct PIN shows the list, tap opens full details',
        (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(200, {'quotes': [_seedRow]}));
      await pumpAdmin(tester, PackAdminRepository(dio: dio));
      await tester.enterText(find.byType(TextField), '1971');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(FilledButton));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('PK-2026-10001'), findsOneWidget);
      expect(find.text('أحمد سيد'), findsOneWidget);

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
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.tap(find.text('نسخ الرقم'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(copied, '0100996057');
      expect(find.text('تم النسخ'), findsOneWidget);
    });

    testWidgets('empty list shows the empty state', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack-admin-quotes',
          (server) => server.reply(200, {'quotes': []}));
      await pumpAdmin(tester, PackAdminRepository(dio: dio));
      await tester.enterText(find.byType(TextField), '1971');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(FilledButton));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('مفيش طلبات لسه'), findsOneWidget);
    });
  });
}
