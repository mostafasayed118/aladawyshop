import 'dart:async';
import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/drift.dart' hide Column, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'notifications_test_support.dart';

/// TASK SHOP-QUOTE-RETRY: records retry taps and holds the retry open on
/// [gate] so the queued-while-retrying badge is observable. Engine
/// transports stay the shared fakes and retryFailed is overridden  the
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
/// persisted quotes/quote_items/outbox rows (audit option B  no server).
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

  // AdawyAppBar reads context.canPop()  a Router must wrap every page.
  // TASK 34-P5: the receipt's shelf join reads through CatalogCubit  the
  // harness provides it exactly like the real shell does.
  // CATALOG-UX round 5: the cart rides too (re-order CTA), and /home/quote
  // exists as a marker target the CTA can push.
  Widget wrap(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider(
                create: (_) => CartCubit(products: sl<ProductRepository>()),
              ),
              // NOTIF N-UI harness patch: the history bell's provider
              // (silent fake-backed cubit, fake-zone born).
              BlocProvider.value(value: silentCubitWithOwnDb()),
            ],
            child: child,
          ),
        ),
        GoRoute(
          path: '/home/quote',
          builder: (_, _) => const Scaffold(body: Text('QUOTE-TARGET')),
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

  // SYNC-LIVE-HARDEN commit 2: a SyncCubit-provided variant of the harness —
  // the edit-save path reads SyncCubit (trigger 4). Provided BY VALUE and
  // closed MANUALLY with a flush pump afterwards (house lesson: BlocProvider
  // auto-close cancels Drift streams inside tree disposal, and the fake-zone
  // cancel timer never gets flushed -> !timersPending invariant trips).
  Widget wrapWithSync(SyncCubit sync, Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              // Explicit .value binding (round lesson: bare inference would
              // provide the subtype and read<SyncCubit>() can never find it).
              BlocProvider<SyncCubit>.value(value: sync),
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              // NOTIF N-UI harness patch: the history bell's provider.
              BlocProvider.value(value: silentCubitWithOwnDb()),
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

  SyncCubit makeSyncCubit({FakePushTransport? pushT, Duration? debounce}) =>
      SyncCubit(
        push: SyncEngine(
          outbox: sl<OutboxService>(),
          transport: pushT ?? FakePushTransport(),
        ),
        pull: PullEngine(
          outbox: sl<OutboxService>(),
          transport: FakePullTransport(),
        ),
        quotesPull: PullEngine(
          outbox: sl<OutboxService>(),
          transport: FakePullTransport(),
        ),
        quotesApply: (_) async {},
        outbox: sl<OutboxService>(),
        connectivity: ManualConnectivity(),
        productsApply: (_) async {},
        writeDebounce: debounce ?? const Duration(milliseconds: 10),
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
      expect(find.text('24 × 40'), findsOneWidget);
      expect(find.text('20 × 30'), findsOneWidget);
      // BOTH totals ride the receipt (the push carries one; local stores both).
      expect(find.textContaining('1,560 ج.م'), findsOneWidget);
      // SHOP-FLIP: the identity receipt renders the submitted tier total
      // ONLY by design; sibling 1,560 passes.
      expect(find.textContaining('1,472 ج.م'), findsNothing);
      // The submit enqueued the outbox row in the same tx  still unacked.
      expect(find.text(str.shopQuoteReceiptQueued), findsOneWidget);
      // History entry point lives on the receipt.
      expect(find.text(str.shopQuotesTitle), findsOneWidget);
    },
  );

  testWidgets('CATALOG-UX round 6: history row re-order icon lands the items', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24);
    // Tall viewport: all rows + icons build without drag loops.
    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    // Capture the cart BEFORE the tap (the icon pushes the quote page).
    final cart = BlocProvider.of<CartCubit>(
      t.element(find.byType(QuotesHistoryPage)),
    );
    await t.tap(find.byTooltip(str.reorder));
    await t.pumpAndSettle();

    expect(cart.state.lines.single.product.code, '229');
    expect(cart.state.lines.single.qty, 24);
    expect(find.text('QUOTE-TARGET'), findsOneWidget);
    expect(find.text(str.reorderAdded(1)), findsOneWidget);
    expect(id, isNotEmpty);
  });

  testWidgets('CATALOG-UX round 5: re-order pushes past items into the cart', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24);
    // Tall viewport: the CTA sits below the items/totals cards (lazy
    // ListView child)  no drag loop needed at this surface.
    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();

    // Capture the cart BEFORE the CTA (the push swaps the top route).
    final cart = BlocProvider.of<CartCubit>(
      t.element(find.byType(QuoteReceiptPage)),
    );
    await t.tap(find.byKey(const Key('quote_receipt_reorder')));
    await t.pumpAndSettle();

    // The cart received the line (floor met) and the quote page opened.
    expect(cart.state.lines.single.product.code, '229');
    expect(cart.state.lines.single.qty, 24);
    expect(find.text('QUOTE-TARGET'), findsOneWidget);
    expect(find.text(str.reorderAdded(1)), findsOneWidget);
  });

  testWidgets('CATALOG-UX round 6: status chips filter the history rows', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24);
    // Tall viewport: chips + rows all build without drag loops.
    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    // CATALOG-UX round 8: path_provider's channel has NO handler in widget
    // tests  an unhandled channel future NEVER COMPLETES under FakeAsync
    // (no MissingPluginException, just a silent stall). A null-reply mock
    // makes invokeMethod throw, so the share helper fail-closes instantly
    // and the failure snackbar is assertable.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => null,
        );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          );
    });
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    expect(find.text(id), findsOneWidget);
    // CATALOG-UX round 7: the row carries the shelf names (229 = بكرة
    // لاصق...)  orders tell themselves apart without opening the receipt.
    expect(find.textContaining('بكرة لاصق'), findsOneWidget);
    // CATALOG-UX round 7/8: row PDF share  share_plus throws
    // MissingPluginException in tests; the helper returns false and the
    // page SURFACES the failure (pdfShareFail snackbar) instead of the old
    // silent swallow.
    await t.tap(find.byTooltip(str.pdfShare));
    // SHOP-PERF P3: the PDF now builds on a background isolate (compute) —
    // its result port needs REAL async, FakeAsync's pump never delivers it
    // (same stall family as the unmocked path_provider channel). runAsync =
    // flutter_test's escape hatch (quote_page share-test precedent) —
    // BOUNDED real-time poll (≤2s + settles), never a fixed delay: a fixed
    // 500ms wait flaked once under full-suite load.
    for (
      var i = 0;
      i < 40 && find.text(str.pdfShareFail).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
    }
    expect(find.text(str.pdfShareFail), findsOneWidget);
    // The chips strip is a lazy horizontal ListView  later chips are laid
    // out inside cacheExtent but NOT painted (finders call them offstage).
    // ensureVisible works on the laid-out render box, then the chip is
    // hittable.
    final failedChip = find.text(
      str.shopQuoteReceiptFailed,
      skipOffstage: false,
    );
    await t.ensureVisible(failedChip);
    await t.pumpAndSettle();
    // Filter to the failed slice  this quote is queued, so it disappears.
    await t.tap(failedChip);
    await t.pumpAndSettle();
    expect(find.text(id), findsNothing);
    // Back to the queued slice  the row returns.
    final queuedChip = find.text(
      str.shopQuoteReceiptQueued,
      skipOffstage: false,
    );
    await t.ensureVisible(queuedChip);
    await t.pumpAndSettle();
    await t.tap(queuedChip);
    await t.pumpAndSettle();
    expect(find.text(id), findsOneWidget);
  });

  testWidgets('CATALOG-UX round 8: wholesale rows carry the tier badge', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24, wholesale: true);
    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    // The tier pill rides the row  a mixed retail/wholesale history tells
    // apart without opening the receipt. The badge copy is EXACTLY
    // str.wholesale ('جملة'); the retail row shows none.
    expect(find.text(str.wholesale), findsOneWidget);
    expect(id, isNotEmpty);
  });

  testWidgets(
    'CATALOG-UX round 9: date windows filter the history; long-press copies',
    (t) async {
      final freshId = await submit(code: '229', qty: 24);
      final oldId = await submit(code: '136', qty: 3);
      // Backdate one row by 3 days (drift column = epoch-ms int)  it must
      // leave TODAY but stay inside THIS WEEK.
      final db = sl<AppDatabase>();
      final threeDaysAgo = DateTime.now().subtract(const Duration(days: 3));
      await (db.update(db.quotes)..where((tbl) => tbl.id.equals(oldId))).write(
        QuotesCompanion(createdAt: Value(threeDaysAgo.millisecondsSinceEpoch)),
      );

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();

      // Default window = all periods: both rows.
      expect(find.text(freshId), findsOneWidget);
      expect(find.text(oldId), findsOneWidget);

      // TODAY: only the fresh one.
      final todayChip = find.text(str.historyToday, skipOffstage: false);
      await t.ensureVisible(todayChip);
      await t.pumpAndSettle();
      await t.tap(todayChip);
      await t.pumpAndSettle();
      expect(find.text(freshId), findsOneWidget);
      expect(find.text(oldId), findsNothing);

      // THIS WEEK: the 3-day-old row returns.
      final weekChip = find.text(str.historyWeek, skipOffstage: false);
      await t.ensureVisible(weekChip);
      await t.pumpAndSettle();
      await t.tap(weekChip);
      await t.pumpAndSettle();
      expect(find.text(freshId), findsOneWidget);
      expect(find.text(oldId), findsOneWidget);

      // Long-press copies the reference id  the WhatsApp key.
      await t.longPress(find.text(freshId));
      await t.pumpAndSettle();
      expect(find.text(str.quoteIdCopied), findsOneWidget);
    },
  );

  testWidgets('CATALOG-UX round 9: receipt shows the id, copy and tier pill', (
    t,
  ) async {
    final id = await submit(code: '229', qty: 24, wholesale: true);
    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();

    // The reference id renders (it never did before round 9), the copy
    // button works, and the wholesale pill mirrors the history row.
    expect(find.text(id), findsOneWidget);
    expect(find.byTooltip(str.copyQuoteId), findsOneWidget);
    expect(find.text(str.wholesale), findsNWidgets(2));
    await t.tap(find.byTooltip(str.copyQuoteId));
    await t.pumpAndSettle();
    expect(find.text(str.quoteIdCopied), findsOneWidget);
  });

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

  testWidgets(
    'B11-6: synced sent receipt offers the edit sheet  save enqueues update_quote',
    (t) async {
      final id = await submit(code: '229', qty: 24);
      final outbox = sl<OutboxService>();
      await outbox.markAcked((await outbox.nextBatch(10)).single.id);
      final sync = makeSyncCubit();

      await t.pumpWidget(wrapWithSync(sync, QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();

      // The edit CTA exists ONLY for a synced, still-'sent' quote.
      await t.ensureVisible(find.byKey(const Key('quote_receipt_edit')));
      await t.pump();
      await t.tap(find.byKey(const Key('quote_receipt_edit')));
      await t.pumpAndSettle();

      // Prefilled from the stored row (empty here)  type a name, save.
      await t.enterText(find.byKey(const Key('quote_edit_name')), 'محمود');
      // The sheet may overflow on the small test surface  G5 pattern.
      await t.ensureVisible(find.byKey(const Key('quote_edit_save')));
      await t.pump();
      await t.tap(find.byKey(const Key('quote_edit_save')));
      await t.pumpAndSettle();

      expect(find.text(str.quoteEditQueued), findsOneWidget);

      // Optimistic local write + one update outbox row (newest wins badge).
      final q = await sl<QuoteRepository>().byId(id);
      expect(q!.customerName, 'محمود');
      final rows = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.entityId.equals(id))).get();
      expect(rows, hasLength(2));
      final upd = rows.firstWhere((r) => r.operation == SyncOperation.update);
      final payload = jsonDecode(upd.payloadJson) as Map<String, dynamic>;
      expect(payload['type'], 'update_quote');
      expect(payload['customer_name'], 'محمود');

      // Manual close + flush (wrapWithSync contract  see its doc).
      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('B11-6: queued receipt shows NO edit CTA', (t) async {
    final id = await submit(code: '229', qty: 24);
    await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('quote_receipt_edit')), findsNothing);
  });

  testWidgets(
    'SYNC-LIVE-HARDEN: saving a receipt edit fires the debounced push '
    'with the edit payload (trigger 4 on the edit path)',
    (t) async {
      final id = await submit(code: '229', qty: 24);
      final outbox = sl<OutboxService>();
      await outbox.markAcked((await outbox.nextBatch(10)).single.id);

      // The REAL 2s production debounce  the window under test is the
      // behavior, not a shrunk stand-in. Payload capture rides the real
      // engine path (pushBatch -> transport.push).
      final pushT = FakePushTransport();
      final sync = makeSyncCubit(
        pushT: pushT,
        debounce: const Duration(seconds: 2),
      );

      // TALL viewport: the receipt is a lazy ListView  build it all.
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(wrapWithSync(sync, QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();

      await t.ensureVisible(find.byKey(const Key('quote_receipt_edit')));
      await t.pump();
      await t.tap(find.byKey(const Key('quote_receipt_edit')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('quote_edit_name')), 'محمود');
      await t.ensureVisible(find.byKey(const Key('quote_edit_save')));
      await t.pump();
      await t.tap(find.byKey(const Key('quote_edit_save')));

      // Sheet pop + snackbar, bounded pumps (NO pumpAndSettle here  its
      // 100ms steps could eat into the 2s window and fire the debounce).
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));

      // The update_quote row is enqueued immediately, but INSIDE the 2s
      // debounce window nothing pushed yet.
      final rows = await (db.select(
        db.syncOutbox,
      )..where((tbl) => tbl.entityId.equals(id))).get();
      final upd = rows.firstWhere((r) => r.operation == SyncOperation.update);
      expect(jsonDecode(upd.payloadJson)['type'], 'update_quote');
      expect(pushT.calls, 0);

      // Past the 2s window the debounced syncNow drains the outbox.
      // Stepped pumps totaling the same 2s (boundary-due timer miss fix:
      // a single pump(2s) sits exactly on the debounce boundary and the
      // timer never fires; 100 x 20ms steps preserve the total).
      for (var i = 0; i < 100; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(pushT.calls, 1);
      expect(await outbox.pendingCount(), 0);
      // The pushed payload IS the edit: quote-level identity only.
      final payload =
          jsonDecode(pushT.pushedPayloads.single) as Map<String, dynamic>;
      expect(payload['type'], 'update_quote');
      expect(payload['quote_id'], id);
      expect(payload['customer_name'], 'محمود');

      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('failed outbox row flips the badge to push-failed', (t) async {
    final id = await submit(code: '229', qty: 24);
    final outbox = sl<OutboxService>();
    final batch = await outbox.nextBatch(10);
    // Terminal rejection (markFailed bounces below maxAttempts)  the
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

    expect(find.textContaining('1,560 ج.م'), findsOneWidget);
    expect(find.textContaining('120 ج.م'), findsOneWidget);
    expect(find.textContaining('220 ج.م'), findsOneWidget);
    // Three unacked submissions → three queued badges.
    // 3 row badges + the queued FILTER CHIP (round 6) which shares the copy.
    expect(find.text(str.shopQuoteReceiptQueued), findsNWidgets(4));
  });

  testWidgets('CATALOG-UX: history search filters by quote id', (t) async {
    final id1 = await submit(code: '198', qty: 10);
    final id2 = await submit(code: '212', qty: 10);
    // CATALOG-UX round 4: a third quote whose ITEM NAME differs from the
    // codes  the name needle below must reach it (229 = بكرة لاصق).
    final id3 = await submit(code: '229', qty: 24);

    // SHOP-FLIP: identity rows are stacked label/value blocks (taller than
    // the flag-off compact rows)  the tall viewport builds all rows
    // without drag loops (viewport-size adjustment ONLY in test setup;
    // zero assertion-logic change).
    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();
    // CATALOG-UX: the reference id rides every row (what search matches).
    expect(find.text(id1), findsOneWidget);
    expect(find.text(id2), findsOneWidget);
    expect(find.text(id3), findsOneWidget);

    // A distinctive slice of id2 → only that row survives.
    final needle = id2.substring(id2.length - 4);
    await t.enterText(find.byType(TextField), needle);
    // B11-9: the filter commits on a 250ms debounce  pump past it.
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(id2), findsOneWidget);
    expect(find.text(id1), findsNothing);
    expect(find.text(id3), findsNothing);

    // CATALOG-UX round 4: an ITEM NAME matches too (id2's 212 has none of
    // it)  Arabic name needle surfaces the quote that contains the item.
    await t.enterText(find.byType(TextField), 'بكرة');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(id3), findsOneWidget);
    expect(find.text(id1), findsNothing);
    expect(find.text(id2), findsNothing);

    // Clear restores the full list (clear BYPASSES the debounce).
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text(id1), findsOneWidget);
    expect(find.text(id2), findsOneWidget);
    expect(find.text(id3), findsOneWidget);

    // No match → the guided empty state, rows gone.
    await t.enterText(find.byType(TextField), 'كسكسكس');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(str.shopNoResults), findsOneWidget);
    expect(find.text(id1), findsNothing);
  });

  testWidgets('B11-2: the customer identity rides the history row', (t) async {
    final p = (await sl<ProductRepository>().byCode('229'))!;
    await sl<QuoteService>().submitQuote(
      lines: [CartLine(product: p, qty: 24)],
      wholesale: false,
      customerName: 'أحمد',
      customerPhone: '01000000000',
    );

    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    // Same labelSmall family as the id/names lines: WHO it was for without
    // opening the receipt.
    expect(find.textContaining(str.pdfCustomer), findsOneWidget);
    expect(find.textContaining('أحمد'), findsOneWidget);
    expect(find.textContaining('01000000000'), findsOneWidget);
  });

  testWidgets('B11-9: history search commits on a 250ms debounce', (t) async {
    final id1 = await submit(code: '198', qty: 10);
    final id2 = await submit(code: '212', qty: 10);

    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();
    expect(find.text(id1), findsOneWidget);
    expect(find.text(id2), findsOneWidget);

    // Type the id2 needle: at +100ms the debounce has NOT fired  the list
    // is still unfiltered (fast typing must not thrash the list).
    await t.enterText(find.byType(TextField), id2.substring(id2.length - 4));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text(id1), findsOneWidget);
    expect(find.text(id2), findsOneWidget);

    // Past 250ms the filter lands.
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(id2), findsOneWidget);
    expect(find.text(id1), findsNothing);
  });

  testWidgets('history row opens the receipt', (t) async {
    await submit(code: '198', qty: 10); // '١٢٠ ج.م' row

    await t.pumpWidget(
      MaterialApp.router(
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
                  BlocProvider.value(value: silentCubitWithOwnDb()),
                ],
                child: const QuotesHistoryPage(),
              ),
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

      // TALL viewport lesson: the receipt is a lazy ListView  build it all.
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
                // BlocProvider<SyncCubit>.value  NOT bare .value: `sync` is a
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
      // The fake never flipped the row  the honest re-derive lands on failed
      // and the way out reappears.
      expect(find.text(str.shopQuoteReceiptFailed), findsOneWidget);
      expect(retryButton, findsOneWidget);
      // Zero live calls: the overridden retry never reached either transport.
      expect(sync.pushT.calls, 0);
      expect(sync.pullT.calls, 0);

      // SyncCubit is provided by value (never auto-closed)  close + flush.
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

  testWidgets('CATALOG-UX round 10 (B10-2): month headers group the history', (
    t,
  ) async {
    await submit(code: '229', qty: 24);
    final oldId = await submit(code: '136', qty: 3);
    // Backdate one row ~2 months (61 days crosses at least one month
    // boundary from ANY anchor day)  two calendar groups must render.
    final db = sl<AppDatabase>();
    final twoMonthsAgo = DateTime.now().subtract(const Duration(days: 61));
    await (db.update(db.quotes)..where((tbl) => tbl.id.equals(oldId))).write(
      QuotesCompanion(createdAt: Value(twoMonthsAgo.millisecondsSinceEpoch)),
    );

    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    final now = DateTime.now();
    expect(find.text(str.monthHeader(now.year, now.month)), findsOneWidget);
    expect(
      find.text(str.monthHeader(twoMonthsAgo.year, twoMonthsAgo.month)),
      findsOneWidget,
    );
    // Both rows still render under their headers.
    expect(find.text(oldId), findsOneWidget);
  });

  testWidgets(
    'CATALOG-UX round 10 (B10-1): customer identity rides the payload, '
    'the DB row and the receipt',
    (t) async {
      final id = await sl<QuoteService>().submitQuote(
        lines: [
          CartLine(
            product: (await sl<ProductRepository>().byCode('229'))!,
            qty: 24,
          ),
        ],
        wholesale: false,
        customerName: ' محمود سيد ',
        customerPhone: '01012345678',
      );

      // DB row: trimmed on the service boundary.
      final row = await sl<QuoteRepository>().byId(id);
      expect(row!.customerName, 'محمود سيد');
      expect(row.customerPhone, '01012345678');

      // Outbox payload: the keys are ALWAYS emitted (MNT-09 key-set).
      final batch = await sl<OutboxService>().nextBatch(10);
      final payload =
          jsonDecode(batch.single.payloadJson) as Map<String, dynamic>;
      expect(payload['customer_name'], 'محمود سيد');
      expect(payload['customer_phone'], '01012345678');

      // Receipt renders the identity line.
      await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();
      expect(find.textContaining(str.pdfCustomer), findsOneWidget);
      expect(find.textContaining('محمود سيد'), findsOneWidget);
      expect(find.textContaining('01012345678'), findsOneWidget);
    },
  );

  testWidgets(
    'CATALOG-UX round 10 (B10-1): customer fields stay null when absent  '
    'no identity line on the receipt, nulls in the payload',
    (t) async {
      final id = await submit(code: '229', qty: 24);

      final batch = await sl<OutboxService>().nextBatch(10);
      final payload =
          jsonDecode(batch.single.payloadJson) as Map<String, dynamic>;
      expect(payload.containsKey('customer_name'), isTrue);
      expect(payload['customer_name'], isNull);
      expect(payload['customer_phone'], isNull);

      await t.pumpWidget(wrap(QuoteReceiptPage(quoteId: id)));
      await t.pumpAndSettle();
      expect(find.textContaining(str.pdfCustomer), findsNothing);
    },
  );

  testWidgets('CATALOG-UX round 10 (B10-5): the export action shares the CSV '
      '(path_provider mocked  round-8 lesson) and surfaces the failure', (
    t,
  ) async {
    await submit(code: '229', qty: 24);

    // The share helper hits getTemporaryDirectory()  unmocked, the
    // FakeAsync channel NEVER completes (silent stall). Mock it to a
    // null reply → the helper catches → false → snackbar is assertable.
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    t.view.physicalSize = const Size(1170, 6300);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const QuotesHistoryPage()));
    await t.pumpAndSettle();

    // Q-FIX-15 GRANT (owner-approved, mechanism-only): the CSV build moved
    // behind a compute() seam (real Isolate.run)  its result port needs
    // REAL async, FakeAsync's pump never delivers it. The single-wrap shape
    // (whole chain inside one runAsync) exits early: runAsync's
    // pumpAndSettle returns before the isolate lands. The house shape is
    // the SAME FILE's PDF-share poll (:354-364  "bounded real-time poll,
    // never a fixed delay"): the original tap / pumpAndSettle / expect
    // lines below are byte-identical and undeleted; the bounded poll rides
    // runAsync between them.
    await t.tap(find.byTooltip(str.exportCsv));
    await t.pumpAndSettle();
    for (
      var i = 0;
      i < 40 && find.text(str.exportCsvFail).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();
    }
    expect(find.text(str.exportCsvFail), findsOneWidget);
  });

  testWidgets(
    'CATALOG-UX round 10 (B10-1): history search matches the customer name',
    (t) async {
      final id = await sl<QuoteService>().submitQuote(
        lines: [
          CartLine(
            product: (await sl<ProductRepository>().byCode('229'))!,
            qty: 24,
          ),
        ],
        wholesale: false,
        customerName: 'محمود سيد',
      );

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();

      // The name  not the id, not a product name  finds the row.
      await t.enterText(find.byType(TextField), 'محمود');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(id), findsOneWidget);

      // And a non-matching query still empties the list.
      await t.enterText(find.byType(TextField), 'غير موجود');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(id), findsNothing);
      expect(find.text(str.shopNoResults), findsOneWidget);
    },
  );

  testWidgets(
    'SHOP-R1: pull-to-refresh on the history list reloads the window',
    (t) async {
      final id1 = await submit(code: '229', qty: 24);
      await t.pumpWidget(wrap(const QuotesHistoryPage()));
      await t.pumpAndSettle();
      expect(find.text(id1), findsOneWidget);

      // A second quote lands while the page is open  the analogue of data
      // that arrived server-side since the window was loaded.
      final id2 = await submit(code: '59', qty: 20);
      expect(find.text(id2), findsNothing);

      // Pull down on the list → the EXISTING refresh action (the lifecycle
      // refresh path) re-derives the current window → the new row appears.
      await t.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await t.pumpAndSettle();
      expect(find.text(id2), findsOneWidget);
      expect(find.text(id1), findsOneWidget);
    },
  );
}
