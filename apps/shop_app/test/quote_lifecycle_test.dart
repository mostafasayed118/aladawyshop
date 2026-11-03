import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// TASK QUOTES-LIFECYCLE: the read-back that teaches the local quote history
/// the server lifecycle (sent→confirmed→ordered→cancelled). (a) service over
/// a fake transport, (b) the history page rendering the lifecycle badge once
/// the fake refresh resolves.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late FakeQuoteLifecycleTransport transport;
  final str = AppStrings('ar');

  Future<void> insertQuote(String id, {String status = 'sent'}) => db
      .into(db.quotes)
      .insert(
        QuotesCompanion.insert(
          id: id,
          companyId: supplies.companyId,
          status: Value(status),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );

  Future<Map<String, String>> statuses() async {
    final rows = await db.select(db.quotes).get();
    return {for (final r in rows) r.id: r.status};
  }

  // AdawyAppBar reads context.canPop()  a Router must wrap every page.
  Widget wrap(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home/quotes',
      routes: [
        GoRoute(
          path: '/home/quotes',
          // CATALOG-UX round 4: the page's name join reads through
          // CatalogCubit  the harness provides it like the shell does.
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              // NOTIF N-UI harness patch: the history bell's provider.
              BlocProvider.value(value: silentCubit(db)),
            ],
            child: child,
          ),
        ),
      ],
    ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<SyncSchemaDb>(db);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
      () => ProductRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteRepository>(
      () => QuoteRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteItemRepository>(
      () => QuoteItemRepository(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<OutboxService>(
      () => OutboxService(db: sl(), company: sl()),
    );
    sl.registerLazySingleton<QuoteService>(
      () => QuoteService(
        quotes: sl(),
        items: sl(),
        products: sl(),
        outbox: sl(),
        company: sl(),
      ),
    );
    transport = FakeQuoteLifecycleTransport();
    sl.registerLazySingleton<QuoteLifecycleService>(
      () => QuoteLifecycleService(
        quotes: sl(),
        transport: transport,
        resolveToken: () async => 'test.jwt.token',
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  group('QuoteLifecycleService (fake transport)', () {
    late QuoteRepository repo;

    setUp(() => repo = QuoteRepository(db: db, company: supplies));

    test(
      '200 partial response updates ONLY the returned ids (R1/R2)',
      () async {
        await insertQuote('q-1');
        await insertQuote('q-2');
        await insertQuote('q-3');
        final fake = FakeQuoteLifecycleTransport(
          onFetch: (_) async => {
            'q-1': 'confirmed',
            'q-2': 'ordered',
            'q-9': 'cancelled', // not a local id  the write matches 0 rows
          },
        );
        final svc = QuoteLifecycleService(
          quotes: repo,
          transport: fake,
          resolveToken: () async => 'jwt-token',
        );

        await svc.refreshStatuses();

        final s = await statuses();
        expect(s['q-1'], 'confirmed');
        expect(s['q-2'], 'ordered');
        // Not returned by the server  untouched (R2).
        expect(s['q-3'], 'sent');
        // One request per refresh; every local id goes out; the member JWT
        // rides along (R1).
        expect(fake.calls, 1);
        expect(fake.lastIds, containsAll(['q-1', 'q-2', 'q-3']));
        expect(fake.lastToken, 'jwt-token');
        // R2: the outbox table is never written.
        expect(await db.select(db.syncOutbox).get(), isEmpty);
      },
    );

    test(
      'unknown status strings are ignored  the row stays local (R2)',
      () async {
        await insertQuote('q-1');
        await insertQuote('q-2');
        final fake = FakeQuoteLifecycleTransport(
          onFetch: (_) async => {'q-1': 'confirmed', 'q-2': 'mystery_state'},
        );
        final svc = QuoteLifecycleService(
          quotes: repo,
          transport: fake,
          resolveToken: () async => 'jwt-token',
        );

        await svc.refreshStatuses();

        final s = await statuses();
        expect(s['q-1'], 'confirmed');
        expect(s['q-2'], 'sent');
      },
    );

    test('transport error → silent no-op, nothing written (R3)', () async {
      await insertQuote('q-1');
      final fake = FakeQuoteLifecycleTransport(error: StateError('offline'));
      final svc = QuoteLifecycleService(
        quotes: repo,
        transport: fake,
        resolveToken: () async => 'jwt-token',
      );

      await svc.refreshStatuses(); // must complete without throwing

      expect((await statuses())['q-1'], 'sent');
      expect(fake.calls, 1);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    });

    test('no signed-in member JWT → skips before the transport (R4)', () async {
      await insertQuote('q-1');
      final fake = FakeQuoteLifecycleTransport();
      await QuoteLifecycleService(
        quotes: repo,
        transport: fake,
        resolveToken: () async => null,
      ).refreshStatuses();
      await QuoteLifecycleService(
        quotes: repo,
        transport: fake,
        resolveToken: () async => '',
      ).refreshStatuses();

      expect(fake.calls, 0);
      expect((await statuses())['q-1'], 'sent');
    });

    test(
      'no local quotes → skips before the transport (empty in.())',
      () async {
        final fake = FakeQuoteLifecycleTransport();
        final svc = QuoteLifecycleService(
          quotes: repo,
          transport: fake,
          resolveToken: () async => 'jwt-token',
        );

        await svc.refreshStatuses();

        expect(fake.calls, 0);
      },
    );
  });

  group('QuotesHistoryPage (read-back trigger, R3/R7b)', () {
    Future<String> submitSeed() async {
      // '229' has an order floor  24 clears it (same shape as the receipt
      // suite's submissions).
      final p = (await sl<ProductRepository>().byCode('229'))!;
      return sl<QuoteService>().submitQuote(
        lines: [CartLine(product: p, qty: 24)],
        wholesale: false,
      );
    }

    testWidgets('renders the lifecycle badge once the fake refresh resolves', (
      t,
    ) async {
      final id = await submitSeed();
      final gate = Completer<Map<String, String>>();
      transport.onFetch = (_) => gate.future;

      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle(); // parked gate  local render only
      // CATALOG-UX round 6: history chips share the badge copy  badge
      // assertions scope to the scroll view (identity rows render the same
      // copy in a surface chip, not a QuoteSyncBadge) so the chips never
      // skew them.
      Finder badge(String text) => find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.text(text),
      );
      // The outbox row is unacked → the local badge is queued…
      expect(badge(str.shopQuoteReceiptQueued), findsOneWidget);
      expect(badge(str.orderConfirmed), findsNothing);
      // …while exactly one read-back went out for this quote's id.
      expect(transport.calls, 1);
      expect(transport.lastIds, [id]);
      expect(transport.lastToken, 'test.jwt.token');

      gate.complete({id: 'confirmed'});
      await t.pumpAndSettle(); // write-back + row re-derive

      expect(badge(str.orderConfirmed), findsOneWidget);
      expect(badge(str.shopQuoteReceiptQueued), findsNothing);
    });

    testWidgets('a failed refresh is silent  the local list keeps working', (
      t,
    ) async {
      await submitSeed();
      final gate = Completer<Map<String, String>>();
      transport.onFetch = (_) => gate.future;

      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();
      Finder badge(String text) => find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.text(text),
      );
      expect(badge(str.shopQuoteReceiptQueued), findsOneWidget);

      gate.completeError(StateError('offline'));
      await t.pumpAndSettle(); // swallowed by the service  no error UI

      expect(badge(str.shopQuoteReceiptQueued), findsOneWidget);
      expect(badge(str.orderConfirmed), findsNothing);
    });
  });
}
