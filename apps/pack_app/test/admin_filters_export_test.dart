import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:go_router/go_router.dart';
import 'package:pack_app/features/admin/contact/contact_admin_repository.dart';
import 'package:pack_app/features/admin/data/pack_admin_auth.dart';
import 'package:pack_app/features/admin/data/pack_admin_repository.dart';
import 'package:pack_app/features/admin/export/domain/export_contact_messages_usecase.dart';
import 'package:pack_app/features/admin/export/domain/export_quotes_usecase.dart';
import 'package:pack_app/features/admin/export/domain/quote_export_failure.dart';
import 'package:pack_app/features/admin/export/domain/quote_export_headers.dart';
import 'package:pack_app/features/admin/presentation/admin_quotes_screen.dart';
import 'package:pack_app/features/admin/presentation/cubit/admin_quotes_cubit.dart';

const _quoteA = {
  'reference': 'PK-2026-10001',
  'product': 'flexible-rolls',
  'layers': '2',
  'shape': 'stand-up',
  'size': '250g',
  'material': 'foil-barrier',
  'finish': 'matte',
  'extras': ['zipper'],
  'quantity': '10000',
  'first_name': 'أحمد',
  'last_name': 'سيد',
  'company': 'شركة النيل',
  'country': 'مصر',
  'email': 'ahmed@nile.com',
  'phone': '0100996057',
  'notes': '',
  'created_at': 1790700000000,
};

/// Two days after [_quoteA] — a date-range filter pinned to quote A's day
/// must exclude this row (TZ-independent: boundaries derive from the quote
/// stamp itself).
final int _quoteBMs = 1790700000000 + 48 * 3600 * 1000;

final Map<String, Object> _quoteB = {
  ..._quoteA,
  'reference': 'PK-2026-10002',
  'first_name': 'سارة',
  'last_name': 'دلتا',
  'created_at': _quoteBMs,
};

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

PackAdminRepository _repo(Dio dio) =>
    PackAdminRepository(dio: dio, tokenProvider: () async => 'test-jwt');

class FakePackAdminAuth implements PackAdminAuth {
  bool signedIn;
  int signOuts = 0;

  FakePackAdminAuth({this.signedIn = false});

  @override
  Future<bool> restore() async => signedIn;

  @override
  Future<void> signIn({required String email, required String password}) =>
      Future.value();

  @override
  Future<void> signOut() async {
    signedIn = false;
    signOuts++;
  }

  @override
  Future<String?> accessToken() async => signedIn ? 'fake-jwt' : null;
}

class _FakeQuotesExport implements ExportQuotesUseCase {
  int calls = 0;
  QuoteExportHeaders? lastHeaders;
  final bool fail;

  _FakeQuotesExport({this.fail = false});

  @override
  Future<Either<QuoteExportFailure, Uint8List>> call({
    required QuoteExportHeaders headers,
  }) async {
    calls++;
    lastHeaders = headers;
    return fail
        ? const Left(QuoteExportGeneration())
        : Right(Uint8List.fromList([1, 2, 3]));
  }
}

class _FakeContactExport implements ExportContactMessagesUseCase {
  int calls = 0;

  @override
  Future<Either<QuoteExportFailure, Uint8List>> call({
    required ContactExportHeaders headers,
  }) async {
    calls++;
    return Right(Uint8List.fromList([4, 5, 6]));
  }
}

const _qHeaders = QuoteExportHeaders(
  sheetName: 'quotes',
  reference: 'ref',
  customer: 'customer',
  company: 'company',
  product: 'product',
  quantity: 'qty',
  email: 'email',
  phone: 'phone',
  notes: 'notes',
  date: 'date',
);

const _cHeaders = ContactExportHeaders(
  sheetName: 'messages',
  reference: 'ref',
  name: 'name',
  email: 'email',
  phone: 'phone',
  message: 'message',
  date: 'date',
);

void main() {
  group('AdminQuotesCubit — TASK PACK-FILTERS (in-memory date filter)', () {
    late (Dio, DioAdapter) http;
    late AdminQuotesCubit cubit;
    late FakePackAdminAuth auth;

    setUp(() {
      http = _mockedHttp();
      http.$2.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteA, _quoteB]),
      );
      auth = FakePackAdminAuth(signedIn: true);
      cubit = AdminQuotesCubit(auth: auth, repo: _repo(http.$1));
    });

    tearDown(() => cubit.close());

    test('no filter set → the full list, identical order', () async {
      await cubit.boot();
      expect(cubit.state.filteredQuotes, hasLength(2));
      expect(cubit.state.filterFrom, isNull);
      expect(cubit.state.filterTo, isNull);
    });

    test('a one-day range keeps only that day\'s quotes', () async {
      await cubit.boot();
      final day = DateTime.fromMillisecondsSinceEpoch(
        1790700000000,
      );
      cubit.setDateFilter(
        from: DateTime(day.year, day.month, day.day),
        to: DateTime(day.year, day.month, day.day),
      );
      expect(cubit.state.filteredQuotes.single.reference, 'PK-2026-10001');
    });

    test('from-only filter behaves as "since"', () async {
      await cubit.boot();
      final day = DateTime.fromMillisecondsSinceEpoch(_quoteBMs);
      cubit.setDateFilter(
        from: DateTime(day.year, day.month, day.day),
      );
      expect(cubit.state.filteredQuotes.single.reference, 'PK-2026-10002');
    });

    test('clearDateFilter restores the full list', () async {
      await cubit.boot();
      final day = DateTime.fromMillisecondsSinceEpoch(1790700000000);
      final dayStart = DateTime(day.year, day.month, day.day);
      cubit.setDateFilter(from: dayStart, to: dayStart);
      expect(cubit.state.filteredQuotes, hasLength(1));
      cubit.clearDateFilter();
      expect(cubit.state.filteredQuotes, hasLength(2));
      expect(cubit.state.filterFrom, isNull);
    });

    test('setDateFilter with no ends clears (documented contract)', () async {
      await cubit.boot();
      final day = DateTime.fromMillisecondsSinceEpoch(1790700000000);
      final dayStart = DateTime(day.year, day.month, day.day);
      cubit.setDateFilter(from: dayStart, to: dayStart);
      expect(cubit.state.filteredQuotes, hasLength(1));
      // Both null = clear — the original implementation silently kept the
      // stale filter (PACK-GROUP-VERIFY).
      cubit.setDateFilter();
      expect(cubit.state.filterFrom, isNull);
      expect(cubit.state.filterTo, isNull);
      expect(cubit.state.filteredQuotes, hasLength(2));
    });

    test(
      'exportQuotes success returns the bytes and never flips the error flag',
      () async {
        await cubit.boot();
        final export = _FakeQuotesExport();
        final bytes = await cubit.exportQuotes(
          useCase: export,
          headers: _qHeaders,
        );
        expect(bytes, isNotNull);
        expect(export.calls, 1);
        expect(cubit.state.exporting, isFalse);
        expect(cubit.state.networkError, isFalse);
      },
    );

    test('exportQuotes generation failure → null + localized error flag',
        () async {
      await cubit.boot();
      final bytes = await cubit.exportQuotes(
        useCase: _FakeQuotesExport(fail: true),
        headers: _qHeaders,
      );
      expect(bytes, isNull);
      expect(cubit.state.exporting, isFalse);
      expect(cubit.state.networkError, isTrue);
    });

    test('exportQuotes unauthorized signs out (fetch-401 contract)', () async {
      await cubit.boot();
      final bytes = await cubit.exportQuotes(
        useCase: _UnauthorizedQuotesExport(),
        headers: _qHeaders,
      );
      expect(bytes, isNull);
      expect(auth.signOuts, 1);
      expect(cubit.state.signedIn, isFalse);
    });

    test('exportContacts routes to the contact use case contract', () async {
      await cubit.boot();
      final export = _FakeContactExport();
      final bytes = await cubit.exportContacts(
        useCase: export,
        headers: _cHeaders,
      );
      expect(bytes, isNotNull);
      expect(cubit.state.exporting, isFalse);
    });
  });

  group('AdminQuotesScreen — TASK PACK-EXPORT-WIRING (widget)', () {
    /// Mocks the path_provider method channel — [writeSucceeds] false makes
    /// getTemporaryDirectory throw (the silent-success regression harness).
    /// No extra dev dependency: the raw method channel is the seam.
    void mockTempDir(WidgetTester tester, {required bool writeSucceeds}) {
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        writeSucceeds
            ? (call) async => switch (call.method) {
                'getTemporaryDirectory' => Directory.systemTemp
                    .createTempSync('pack_export_test')
                    .path,
                _ => null,
              }
            : (call) async => throw PlatformException(code: 'unavailable'),
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));
    }

    Future<void> pumpAdmin(
      WidgetTester tester, {
      required PackAdminRepository repo,
      required PackAdminAuth auth,
      ExportQuotesUseCase? quotesExport,
      ExportContactMessagesUseCase? contactExport,
      ContactAdminRepository? contactRepo,
      Size physicalSize = const Size(1170, 2532),
      double devicePixelRatio = 3.0,
      bool tempDirWorks = true,
    }) async {
      tester.view.physicalSize = physicalSize;
      tester.view.devicePixelRatio = devicePixelRatio;
      addTearDown(tester.view.reset);
      mockTempDir(tester, writeSucceeds: tempDirWorks);
      final router = GoRouter(
        initialLocation: '/admin',
        routes: [
          GoRoute(
            path: '/admin',
            builder:
                (_, _) => AdminQuotesScreen(
                  repo: repo,
                  auth: auth,
                  contactRepo: contactRepo,
                  quotesExport: quotesExport,
                  contactExport: contactExport,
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

    testWidgets('export action calls the quotes use case (share sheet '
        'absence is a silent no-op in tests)', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteA]),
      );
      final export = _FakeQuotesExport();
      await pumpAdmin(
        tester,
        repo: _repo(dio),
        auth: FakePackAdminAuth(signedIn: true),
        quotesExport: export,
      );
      expect(find.byIcon(Icons.ios_share), findsOneWidget);
      await tester.tap(find.byIcon(Icons.ios_share));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(export.calls, 1);
      expect(export.lastHeaders, isNotNull);
      expect(find.byIcon(Icons.ios_share), findsOneWidget);
    });

    testWidgets('export failure surfaces the localized load-error snackbar',
        (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteA]),
      );
      await pumpAdmin(
        tester,
        repo: _repo(dio),
        auth: FakePackAdminAuth(signedIn: true),
        quotesExport: _FakeQuotesExport(fail: true),
      );
      await tester.tap(find.byIcon(Icons.ios_share));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('تعذر التحميل — جرب تاني'), findsOneWidget);
    });

    testWidgets('FILE-WRITE failure surfaces the localized error too — '
        'never a silent success (PACK-GROUP-VERIFY)', (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteA]),
      );
      await pumpAdmin(
        tester,
        repo: _repo(dio),
        auth: FakePackAdminAuth(signedIn: true),
        quotesExport: _FakeQuotesExport(),
        tempDirWorks: false, // getTemporaryDirectory throws
      );
      await tester.tap(find.byIcon(Icons.ios_share));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('تعذر التحميل — جرب تاني'), findsOneWidget);
      // And the export action is re-enabled (the spinner cleared).
      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.ios_share),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('messages tab export routes to the contact use case',
        (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteA]),
      );
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, []),
      );
      final quotesExport = _FakeQuotesExport();
      final contactExport = _FakeContactExport();
      await pumpAdmin(
        tester,
        repo: _repo(dio),
        auth: FakePackAdminAuth(signedIn: true),
        quotesExport: quotesExport,
        contactExport: contactExport,
        // The contact console must ride the MOCKED dio — the lazily-built
        // default would fire a real HTTP call in tests.
        contactRepo: ContactAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
      );
      await tester.tap(find.text('الرسايل'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));
      // The tab switch landed: the contact console renders its empty state.
      expect(find.text('مفيش رسايل لسه'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.ios_share));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(quotesExport.calls, 0);
      expect(contactExport.calls, 1);
    });

    testWidgets('date filter icon opens the Material range picker',
        (tester) async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(200, [_quoteA]),
      );
      await pumpAdmin(
        tester,
        repo: _repo(dio),
        auth: FakePackAdminAuth(signedIn: true),
        // Desktop viewport (1440x900 logical): the picker dialog's own
        // header row overflows at the default tiny mobile surface (the
        // AHEM test-glyph lesson) — a Material-owned layout, not ours.
        physicalSize: const Size(2880, 1800),
        devicePixelRatio: 2.0,
      );
      await tester.tap(find.byIcon(Icons.filter_alt_outlined));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      // The picker dialog is up — its own dialog chrome.
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
    });
  });
}

/// Always-unauthorized quotes export — drives the sign-out contract.
class _UnauthorizedQuotesExport implements ExportQuotesUseCase {
  @override
  Future<Either<QuoteExportFailure, Uint8List>> call({
    required QuoteExportHeaders headers,
  }) async => const Left(QuoteExportUnauthorized());
}
