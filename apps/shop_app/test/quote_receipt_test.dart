import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';

/// TASK SHOP-QUOTE-RETRY: records retry taps and holds the retry open on
/// [gate] so the queued-while-retrying badge is observable. Engine
/// transports stay the shared fakes and retryFailed is overridden — the
/// engine seam is never reached, so the suite makes ZERO live calls.
class _FakeSyncCubit extends SyncCubit {
  final Completer<void> gate;
  final FakePushTransport pushT;
  final FakePullTransport pullT;
  int retryCalls = 0;

  _FakeSyncCubit(Completer<void> gate, {required OutboxService outbox})
    : this._raw(gate, outbox, FakePushTransport(), FakePullTransport());

  _FakeSyncCubit._raw(this.gate, OutboxService outbox, this.pushT, this.pullT)
    : super(
        push: SyncEngine(outbox: outbox, transport: pushT),
        pull: PullEngine(outbox: outbox, transport: pullT),
        quotesPull: PullEngine(outbox: outbox, transport: pullT),
        quotesApply: (_) async {},
        outbox: outbox,
        connectivity: ManualConnectivity(),
        productsApply: (_) async {},
      );

  @override
  Future<void> retryFailed() async {
    retryCalls++;
    await gate.future;
  }
}

/// TASK SHOP-RECEIPT: client-only receipt + history over the locally
/// persisted quotes/quote_items/outbox rows (audit option B — no server).
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

  Future<String> submit({
    required String code,
    required int qty,
    bool wholesale = false,
  }) async {
    final p = (await sl<ProductRepository>().byCode(code))!;
    return sl<QuoteService>().submitQuote(
      lines: [CartLine(product: p, qty: qty)],
      wholesale: wholesale,
    );
  }

  // AdawyAppBar reads context.canPop() — a Router must wrap every page.
  // TASK 34-P5: the receipt's shelf join reads through CatalogCubit — the
  // harness provides it exactly like the real shell does.
  Widget wrap(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider(
            create: (_) => CatalogCubit(repo: sl<ProductRepository>())..load(),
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
    final supplies = CompanyConfig('supplies');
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
    // QUOTES-LIFECYCLE: the history page fires the read-back in initState —
    // this suite's suite-badge assertions stay outbox-driven, so the token
    // seam returns null (service skips before the transport, R4).
    sl.registerLazySingleton<QuoteLifecycleService>(
      () => QuoteLifecycleService(
        quotes: sl(),
        transport: FakeQuoteLifecycleTransport(),
        resolveToken: () async => null,
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  testWidgets(
    'receipt renders stored lines, both totals and the queued badge',
    (t) async {
      // '229' ×24 (40 retail) + '59' ×20 (30) → retail 1560 / wholesale 1472.
      final p229 = (await sl<ProductRepository>().byCode('229'))!;
      final p59 = (await sl<ProductRepository>().byCode('59'))!;
      final id = await sl<QuoteService>().submitQuote(
        lines: [
          CartLine(product: p229, qty: 24),
          CartLine(product: p59, qty: 20),
        ],
        wholesale: false,
      );

      await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();

      // Item names resolve from the shelf join (local product ids).
      expect(find.textContaining('بكرة لاصق'), findsOneWidget);
      expect(find.textContaining('كوب شاي ورق'), findsOneWidget);
      // Snapshot prices, not live ones: 24 × 40 and 20 × 30.
      expect(find.text('24 × 40 ج.م'), findsOneWidget);
      expect(find.text('20 × 30 ج.م'), findsOneWidget);
      // BOTH totals ride the receipt (the push carries one; local stores both).
      expect(find.textContaining('1560 ج.م'), findsOneWidget);
      expect(find.textContaining('1472 ج.م'), findsOneWidget);
      // The submit enqueued the outbox row in the same tx — still unacked.
      expect(find.text(str.shopQuoteReceiptQueued), findsOneWidget);
      // History entry point lives on the receipt.
      expect(find.text(str.shopQuotesTitle), findsOneWidget);
    },
  );

  testWidgets('acknowledged outbox row flips the badge to synced', (t) async {
    final id = await submit(code: '229', qty: 24);
    final outbox = sl<OutboxService>();
    final batch = await outbox.nextBatch(10);
    expect(batch, hasLength(1));
    await outbox.markAcked(batch.single.id);

    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();

    expect(find.text(str.shopQuoteReceiptSynced), findsOneWidget);
    expect(find.text(str.shopQuoteReceiptQueued), findsNothing);
  });

  testWidgets('failed outbox row flips the badge to push-failed', (t) async {
    final id = await submit(code: '229', qty: 24);
    final outbox = sl<OutboxService>();
    final batch = await outbox.nextBatch(10);
    // Terminal rejection (markFailed bounces below maxAttempts) — the
    // receipt badge models the parked state.
    await outbox.markFailedFinal(batch.single.id, 'boom');

    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();

    expect(find.text(str.shopQuoteReceiptFailed), findsOneWidget);
  });

  testWidgets('history lists every local quote, newest first (tall viewport)', (
    t,
  ) async {
    // Distinct tier totals: 1560 / 120 / 220.
    final p229 = (await sl<ProductRepository>().byCode('229'))!;
    final p59 = (await sl<ProductRepository>().byCode('59'))!;
    await sl<QuoteService>().submitQuote(
      lines: [
        CartLine(product: p229, qty: 24),
        CartLine(product: p59, qty: 20),
      ],
      wholesale: false,
    );
    await submit(code: '198', qty: 10); // 120
    await submit(code: '212', qty: 10); // 220

    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    expect(find.textContaining('1560 ج.م'), findsOneWidget);
    expect(find.textContaining('120 ج.م'), findsOneWidget);
    expect(find.textContaining('220 ج.م'), findsOneWidget);
    // Three unacked submissions → three queued badges.
    expect(find.text(str.shopQuoteReceiptQueued), findsNWidgets(3));
  });

  testWidgets('history row opens the receipt', (t) async {
    await submit(code: '198', qty: 10); // '120 ج.م' row

    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/home/quotes',
          routes: [
            GoRoute(
              path: '/home/quotes',
              builder: (_, _) => const QuotesHistoryPage(),
            ),
            GoRoute(
              path: '/home/quotes/:id',
              builder: (_, s) => BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
                child: QuoteReceiptPage(quoteId: s.pathParameters['id']!),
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
      ),
    );
    await t.pumpAndSettle();

    await t.tap(
      find.ancestor(
        of: find.textContaining('120 ج.م'),
        matching: find.byType(InkWell),
      ),
    );
    await t.pumpAndSettle();

    expect(find.textContaining('أعواد شيش طاووك'), findsOneWidget);
    expect(find.text(str.shopQuoteReceiptTitle), findsOneWidget);
  });

  testWidgets(
    'TASK SHOP-QUOTE-RETRY: failed badge → retry button; tap hands the '
    'row to SyncCubit (fake, zero live calls)',
    (t) async {
      final id = await submit(code: '229', qty: 24);
      final outbox = sl<OutboxService>();
      final batch = await outbox.nextBatch(10);
      await outbox.markFailedFinal(batch.single.id, 'boom');
      final gate = Completer<void>();
      final sync = _FakeSyncCubit(gate, outbox: outbox);

      // TALL viewport lesson: the receipt is a lazy ListView — build it all.
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/',
            routes: [
              GoRoute(
                path: '/',
                // BlocProvider<SyncCubit>.value — NOT bare .value: `sync` is a
                // _FakeSyncCubit, and bare inference would provide that subtype,
                // which context.read<SyncCubit>() can never find.
                // TASK 34-P5: CatalogCubit rides along for the shelf join.
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider<SyncCubit>.value(value: sync),
                    BlocProvider(
                      create: (_) =>
                          CatalogCubit(repo: sl<ProductRepository>())..load(),
                    ),
                  ],
                  child: QuoteReceiptPage(quoteId: id),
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
        ),
      );
      await t.pumpAndSettle();

      final retryButton = find.byKey(const Key('quote_receipt_retry'));
      expect(find.text(str.shopQuoteReceiptFailed), findsOneWidget);
      expect(retryButton, findsOneWidget);

      await t.tap(retryButton);
      await t.pump(); // _retry pins the badge to queued on the first frame
      expect(find.text(str.shopQuoteReceiptQueued), findsOneWidget);
      expect(find.text(str.shopQuoteReceiptFailed), findsNothing);
      expect(retryButton, findsNothing); // hidden while retrying (double-tap)
      expect(sync.retryCalls, 1);

      gate.complete(); // the push attempt returns
      await t.pumpAndSettle();
      // The fake never flipped the row — the honest re-derive lands on failed
      // and the way out reappears.
      expect(find.text(str.shopQuoteReceiptFailed), findsOneWidget);
      expect(retryButton, findsOneWidget);
      // Zero live calls: the overridden retry never reached either transport.
      expect(sync.pushT.calls, 0);
      expect(sync.pullT.calls, 0);

      // SyncCubit is provided by value (never auto-closed) — close + flush.
      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('TASK SHOP-QUOTE-RETRY: synced receipt shows NO retry button', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24);
    final outbox = sl<OutboxService>();
    final batch = await outbox.nextBatch(10);
    await outbox.markAcked(batch.single.id);

    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();

    expect(find.text(str.shopQuoteReceiptSynced), findsOneWidget);
    expect(find.byKey(const Key('quote_receipt_retry')), findsNothing);
  });

  testWidgets('TASK SHOP-QUOTE-RETRY: queued receipt shows NO retry button', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24);

    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();

    expect(find.text(str.shopQuoteReceiptQueued), findsOneWidget);
    expect(find.byKey(const Key('quote_receipt_retry')), findsNothing);
  });
}
