import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/admin/contact/contact_admin_repository.dart';
import 'package:pack_app/features/admin/data/pack_admin_auth.dart';
import 'package:pack_app/features/admin/data/pack_admin_repository.dart';
import 'package:pack_app/features/admin/presentation/admin_quotes_screen.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';

const _quoteSeed = {
  'reference': 'PK-2026-10001',
  'first_name': 'أحمد',
  'last_name': 'سيد',
  'created_at': 1790700000000,
};

const _contactSeed = {
  'ref': 'CT-2026-10001',
  'name': 'منى كمال',
  'email': 'mona@nile.com',
  'phone': '01112223334',
  'message': 'عايزة أعرف أسعار الأكياس المطبوعة',
  'created_at': 1790700000000,
};

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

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

/// R2 wiring gates (UI-KIT-R1 adoption) for the pack admin console and the
/// catalog shelf: the listload-failure surface carries a retry that
/// re-fires the fetch WITHOUT credential re-entry, the contact console's
/// failure carries the shared AdawyErrorRetryRow, and the three R2 empty
/// states render through the shared AdawyEmptyState.
void main() {
  final str = AppStrings('ar');

  Future<void> pumpAdmin(
    WidgetTester tester, {
    required PackAdminRepository repo,
    required PackAdminAuth auth,
    ContactAdminRepository? contactRepo,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/admin',
      routes: [
        GoRoute(
          path: '/admin',
          builder: (_, _) => AdminQuotesScreen(
            repo: repo,
            auth: auth,
            // The contact console must ride the MOCKED dio — the
            // lazily-built default resolves SupabaseConfig fail-closed in
            // tests (no dart-defines).
            contactRepo: contactRepo,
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
    'admin listload failure: the login-form retry re-fires retryLoad() '
    '(no credential re-entry)',
    (tester) async {
      final (dio, adapter) = _mockedHttp();
      // Restore signs straight in → the listload fails → back to the login
      // form with the network error + R2 retry affordance.
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(500, {'message': 'boom'}),
      );
      await pumpAdmin(
        tester,
        repo: PackAdminRepository(dio: dio, tokenProvider: () async => 't'),
        auth: FakePackAdminAuth(signedIn: true),
      );

      expect(find.text(str.packAdminLoadError), findsOneWidget);
      expect(find.widgetWithText(TextButton, str.commonRetry), findsOneWidget);

      // Retry: ONLY the fetch re-runs (last registered mock wins).
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteSeed]),
      );
      await tester.tap(find.widgetWithText(TextButton, str.commonRetry));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('PK-2026-10001'), findsOneWidget);
      expect(find.widgetWithText(TextButton, str.commonRetry), findsNothing);
    },
  );

  testWidgets(
    'contact console failure renders ErrorRetryRow; retry re-fires the fetch',
    (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteSeed]),
      );
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(500, {'message': 'boom'}),
      );
      await pumpAdmin(
        tester,
        repo: PackAdminRepository(dio: dio, tokenProvider: () async => 't'),
        auth: FakePackAdminAuth(signedIn: true),
        contactRepo: ContactAdminRepository(
          dio: dio,
          tokenProvider: () async => 't',
        ),
      );
      await openMessages(tester);

      expect(find.byType(AdawyErrorRetryRow), findsOneWidget);
      expect(find.text(str.packAdminLoadError), findsOneWidget);
      expect(find.text(str.commonRetry), findsOneWidget);

      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, [_contactSeed]),
      );
      await tester.tap(find.text(str.commonRetry));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AdawyErrorRetryRow), findsNothing);
      expect(find.text('CT-2026-10001'), findsOneWidget);
    },
  );

  testWidgets('catalog empty state: CTA clears the filters back to the shelf', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 6300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PackApp());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text(str.packNavCatalog));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    // TASK 34-P3: search is debounced 250ms — advance the fake clock.
    await tester.enterText(find.byType(TextField), 'zzzz-no-match');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(AdawyEmptyState), findsOneWidget);
    expect(find.text(str.packNoResults), findsOneWidget);
    expect(find.text(str.commonEmptyCta), findsOneWidget);

    await tester.tap(find.text(str.commonEmptyCta));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(AdawyEmptyState), findsNothing);
    expect(find.byType(ProductCard, skipOffstage: false), findsNWidgets(15));
  });

  testWidgets('admin quotes console empty state renders the shared kit', (
    tester,
  ) async {
    final (dio, adapter) = _mockedHttp();
    adapter.onGet('/pack_quotes', (server) => server.reply(200, []));
    await pumpAdmin(
      tester,
      repo: PackAdminRepository(dio: dio, tokenProvider: () async => 't'),
      auth: FakePackAdminAuth(signedIn: true),
    );

    expect(find.byType(AdawyEmptyState), findsOneWidget);
    expect(find.text(str.packAdminEmpty), findsOneWidget);
  });

  testWidgets('contact console empty state renders the shared kit', (
    tester,
  ) async {
    final (dio, adapter) = _mockedHttp();
    adapter.onGet(
      '/pack_quotes',
      (server) => server.reply(200, [_quoteSeed]),
    );
    adapter.onGet(
      '/pack_contact_messages',
      (server) => server.reply(200, []),
    );
    await pumpAdmin(
      tester,
      repo: PackAdminRepository(dio: dio, tokenProvider: () async => 't'),
      auth: FakePackAdminAuth(signedIn: true),
      contactRepo: ContactAdminRepository(
        dio: dio,
        tokenProvider: () async => 't',
      ),
    );
    await openMessages(tester);

    expect(find.byType(AdawyEmptyState), findsOneWidget);
    expect(find.text(str.packContactAdminEmpty), findsOneWidget);
  });
}
