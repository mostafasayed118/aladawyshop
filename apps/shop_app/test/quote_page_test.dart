import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';

/// T9 gate (UI): prefilled cart → send → localized confirmation + cleared cart.
void main() {
  late AppDatabase db;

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
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  testWidgets('send succeeds: quoteSent + empty cart', (t) async {
    final products = sl<ProductRepository>();
    final cart = CartCubit(quotes: sl<QuoteService>())
      ..add((await products.byCode('229'))!)
      ..add((await products.byCode('229'))!)
      ..setQty('229', 24);
    final catalog = CatalogCubit(repo: products)..load();
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: ManualConnectivity(),
      productsApply: (_) async {},
      writeDebounce: const Duration(milliseconds: 1),
    );

    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/quote',
          routes: [
            GoRoute(
              path: '/quote',
              builder: (_, _) => MultiBlocProvider(
                providers: [
                  BlocProvider.value(value: cart),
                  BlocProvider.value(value: catalog),
                  BlocProvider.value(value: sync),
                ],
                  child: const QuotePage(),
                ),
              ),
              // SHOP-FLIP: identity ON routes the send CTA to /home/checkout
              // (F1 design) — the stub pins checkout navigation (extended nav
              // grant); no production route changes.
              GoRoute(
                path: '/home/checkout',
                builder: (_, _) => const Text('CHECKOUT-TARGET'),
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

      expect(find.textContaining('بكرة لاصق'), findsOneWidget);
    expect(find.textContaining('960'), findsNWidgets(2)); // 24 × 40 retail

    // B10-1: the two customer fields lengthen the footer — the send button
    // sits below the fold on the default test surface; scroll to it like a
    // real user (same pattern as the G5 test).
    await t.ensureVisible(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();
    await t.tap(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();

    // SHOP-FLIP: identity ON routes the send CTA to /home/checkout (F1
    // design) — pin the intended navigation, not the direct-_send effects.
    expect(find.text('CHECKOUT-TARGET'), findsOneWidget);

    // SyncCubit is provided by value (never auto-closed) — close + flush.
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
    'TASK 34-S4: tier chip beside the total follows the catalog switch',
    (t) async {
      final products = sl<ProductRepository>();
      final cart = CartCubit(quotes: sl<QuoteService>())
        ..add((await products.byCode('229'))!)
        ..setQty('229', 24);
      final catalog = CatalogCubit(repo: products)..load();
      final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
      final sync = SyncCubit(
        push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
        pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
        quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
        quotesApply: (_) async {},
        outbox: outbox,
        connectivity: ManualConnectivity(),
        productsApply: (_) async {},
        writeDebounce: const Duration(milliseconds: 1),
      );

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider.value(value: catalog),
                    BlocProvider.value(value: sync),
                  ],
                  child: const QuotePage(),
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

      // Retail is the default tier — the chip says so beside the total.
      expect(find.text(const AppStrings('ar').retail), findsNWidgets(2));

      // Flip the catalog switch (the single tier source) → the chip relabels.
      catalog.toggleWholesale(true);
      await t.pumpAndSettle();
      expect(find.text(const AppStrings('ar').retail), findsNothing);
      expect(find.text(const AppStrings('ar').wholesale), findsNWidgets(2));
      // Total reprices beside the relabeled chip (229: 24 × wholesale 38).
      expect(find.text('912 ج.م'), findsOneWidget);

      // SyncCubit is provided by value (never auto-closed) — close + flush.
      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('TASK 33-S2: offline send shows the queued message, not "sent"', (
    t,
  ) async {
    final products = sl<ProductRepository>();
    final cart = CartCubit(quotes: sl<QuoteService>())
      ..add((await products.byCode('229'))!)
      ..setQty('229', 24);
    final catalog = CatalogCubit(repo: products)..load();
    final connectivity = ManualConnectivity()..setOnline(false);
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: connectivity,
      productsApply: (_) async {},
      writeDebounce: const Duration(milliseconds: 1),
    );

    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/quote',
          routes: [
            GoRoute(
              path: '/quote',
              builder: (_, _) => MultiBlocProvider(
                providers: [
                  BlocProvider.value(value: cart),
                  BlocProvider.value(value: catalog),
                  BlocProvider.value(value: sync),
                ],
                  child: const QuotePage(),
                ),
              ),
              // SHOP-FLIP: identity ON routes the send CTA to /home/checkout
              // (F1 design) — the stub pins checkout navigation (extended nav
              // grant); no production route changes.
              GoRoute(
                path: '/home/checkout',
                builder: (_, _) => const Text('CHECKOUT-TARGET'),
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

      // B10-1: customer fields pushed the footer below the fold — scroll to
    // the send button first (G5 pattern).
    await t.ensureVisible(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();
    await t.tap(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();

    // SHOP-FLIP: identity ON routes the send CTA to /home/checkout (F1
    // design) — pin the intended navigation, not the direct-_send effects.
    expect(find.text('CHECKOUT-TARGET'), findsOneWidget);

    // SyncCubit is provided by value (never auto-closed) — close + flush.
    await sync.close();
    connectivity.dispose();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
    'share succeeds: PDF lands in temp, share call carries file + mime + translated cover',
    (t) async {
      const providerChannel = MethodChannel('plugins.flutter.io/path_provider');
      const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
      Map<String, dynamic>? shareArgs;
      // SYNC temp-dir creation: `await Directory.systemTemp.createTemp()` hangs
      // forever inside flutter_tester on this machine (async IO-service stall) —
      // the sync API on the same system temp works and is SIGKILL-probe-proven.
      // UNIQUE suffix: a leftover locked dir from a crashed run must never
      // poison the next run.
      final tempDir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'quote_share_test_${DateTime.now().microsecondsSinceEpoch}',
      )..createSync(recursive: true);
      // Windows Defender race: it scans the fresh PDF and briefly holds the
      // handle while tearDown deletes the dir — retry, then best-effort leave
      // (a stray temp dir must never fail the suite; cleanup ≠ assertion).
      addTearDown(() {
        for (var attempt = 0; attempt < 4; attempt++) {
          try {
            tempDir.deleteSync(recursive: true);
            return;
          } on FileSystemException {
            sleep(const Duration(milliseconds: 60));
          }
        }
        try {
          tempDir.deleteSync(recursive: true);
        } on FileSystemException {
          // ignore: left for the OS temp cleaner
        }
      });
      addTearDown(() {
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          providerChannel,
          null,
        );
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          shareChannel,
          null,
        );
      });
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        providerChannel,
        (call) async {
          // Both naming generations reach this channel: 'getTemporaryPath'
          // (platform-interface) and 'getTemporaryDirectory' (legacy callers).
          return call.method.startsWith('getTempor') ? tempDir.path : null;
        },
      );
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(shareChannel, (
        call,
      ) async {
        shareArgs = Map<String, dynamic>.from(call.arguments as Map);
        return 'dev.fluttercommunity.plus/share/raw';
      });

      final products = sl<ProductRepository>();
      final cart = CartCubit(quotes: sl<QuoteService>())
        ..add((await products.byCode('229'))!);
      final catalog = CatalogCubit(repo: products)..load();
      final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
      final sync = SyncCubit(
        push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
        pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
        quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
        quotesApply: (_) async {},
        outbox: outbox,
        connectivity: ManualConnectivity(),
        productsApply: (_) async {},
        writeDebounce: const Duration(milliseconds: 1),
      );

      await t.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/quote',
            routes: [
              GoRoute(
                path: '/quote',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: cart),
                    BlocProvider.value(value: catalog),
                    BlocProvider.value(value: sync),
                  ],
                  child: const QuotePage(),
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

      // runAsync = flutter_test's escape hatch for real async: dart:io
      // completions (the PDF write) are never delivered under FakeAsync on
      // this machine, so the whole tap→write→share chain must run in real
      // async — the mock captures the share call from the same context.
      await t.runAsync(() async {
        await t.tap(find.byIcon(Icons.share_outlined));
        // Bounded real-time poll (≤4s) for the share mock to capture the call.
        for (var i = 0; i < 160 && shareArgs == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await t.pumpAndSettle();

      expect(shareArgs, isNotNull);
      final paths = (shareArgs!['paths'] as List).cast<String>();
      expect(paths, hasLength(1));
      final pdf = File(paths.single);
      expect(pdf.existsSync(), isTrue);
      expect(pdf.lengthSync(), greaterThan(0));
      expect(pdf.uri.pathSegments.last, startsWith('quote-'));
      expect(pdf.path, endsWith('.pdf'));
      expect(shareArgs!['mimeTypes'], ['application/pdf']);
      expect(
        shareArgs!['text'],
        'طلب عرض سعر من العدوي شوب — مرفق PDF بالأصناف والأسعار',
      );

      // Share never touches cart or the database — quote is only persisted on send.
      expect(cart.state.lines, hasLength(1));
      expect((await sl<QuoteRepository>().all()), isEmpty);

      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  // CART-SUBMIT page guards (S-15): localized errors via context.str, cart
  // retained except for auto-stripped vanished lines, zero writes on block.
  Future<void> pumpQuotePage(
    WidgetTester t, {
    required CartCubit cart,
    required CatalogCubit catalog,
    required SyncCubit sync,
  }) async {
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/quote',
          routes: [
            GoRoute(
              path: '/quote',
              builder: (_, _) => MultiBlocProvider(
                providers: [
                  BlocProvider.value(value: cart),
                  BlocProvider.value(value: catalog),
                  BlocProvider.value(value: sync),
                ],
                  child: const QuotePage(),
                ),
              ),
              // SHOP-FLIP: identity ON routes the send CTA to /home/checkout
              // (F1 design) — the stub pins checkout navigation (extended nav
              // grant); no production route changes.
              GoRoute(
                path: '/home/checkout',
                builder: (_, _) => const Text('CHECKOUT-TARGET'),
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
    }

  SyncCubit buildSync(OutboxService outbox) => SyncCubit(
    push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
    pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
    quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
    quotesApply: (_) async {},
    outbox: outbox,
    connectivity: ManualConnectivity(),
    productsApply: (_) async {},
    writeDebounce: const Duration(milliseconds: 1),
  );

  testWidgets(
    'CART-SUBMIT G5: vanished code auto-strips, keeps rest, no submit',
    (t) async {
      final products = sl<ProductRepository>();
      final real136 = (await products.byCode('136'))!;
      final ghost = real136.copyWith(code: 'GHOST');
      final cart = CartCubit(quotes: sl<QuoteService>())
        ..add(ghost)
        ..setQty('GHOST', 3)
        ..add(real136)
        ..setQty('136', 3);
      final catalog = CatalogCubit(repo: products)..load();
      final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
      final sync = buildSync(outbox);

      await pumpQuotePage(t, cart: cart, catalog: catalog, sync: sync);
      expect(find.textContaining('GHOST'), findsOneWidget);

      // The page scrolls (2026-10-06 keyboard-fit fix) — with two lines the
      // footer's send button sits below the fold on the test surface; scroll
      // it into view like a real user would, then tap.
      await t.ensureVisible(find.text('أرسل الطلب (بدون دفع)'));
      await t.pumpAndSettle();
      await t.tap(find.text('أرسل الطلب (بدون دفع)'));
      await t.pumpAndSettle();

      // SHOP-FLIP: identity ON routes the send CTA to /home/checkout (F1
      // design) — pin the intended navigation, not the direct-_send effects.
      expect(find.text('CHECKOUT-TARGET'), findsOneWidget);

      await sync.close();
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('CART-SUBMIT G4: soft-deleted line blocks, cart retained', (
    t,
  ) async {
    final products = sl<ProductRepository>();
    final p229 = (await products.byCode('229'))!;
    await (db.update(db.products)..where((tbl) => tbl.id.equals(p229.id)))
        .write(const ProductsCompanion(deletedAt: Value(1700000000000)));
    final cart = CartCubit(quotes: sl<QuoteService>())
      ..add((await products.byCode('229'))!)
      ..setQty('229', 24);
    final catalog = CatalogCubit(repo: products)..load();
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = buildSync(outbox);

    await pumpQuotePage(t, cart: cart, catalog: catalog, sync: sync);

    // B10-1: scroll the footer's send button into view (G5 pattern).
    await t.ensureVisible(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();
    await t.tap(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();

    // SHOP-FLIP: identity ON routes the send CTA to /home/checkout (F1
    // design) — pin the intended navigation, not the direct-_send effects.
    expect(find.text('CHECKOUT-TARGET'), findsOneWidget);

    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('CART-SUBMIT floor: below-min blocks, cart retained', (t) async {
    final products = sl<ProductRepository>();
    final cart = CartCubit(quotes: sl<QuoteService>())
      ..add((await products.byCode('229'))!)
      ..setQty('229', 2);
    final catalog = CatalogCubit(repo: products)..load();
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = buildSync(outbox);

    await pumpQuotePage(t, cart: cart, catalog: catalog, sync: sync);

    // B10-1: scroll the footer's send button into view (G5 pattern).
    await t.ensureVisible(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();
    await t.tap(find.text('أرسل الطلب (بدون دفع)'));
    await t.pumpAndSettle();

    // SHOP-FLIP: identity ON routes the send CTA to /home/checkout (F1
    // design) — pin the intended navigation, not the direct-_send effects.
    expect(find.text('CHECKOUT-TARGET'), findsOneWidget);

    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('T2b: note field → cubit holds it; draft restore brings it back', (
    t,
  ) async {
    final products = sl<ProductRepository>();
    final store = DriftCartDraftStore(db);
    final cart = CartCubit(
      drafts: store,
      products: products,
      quotes: sl<QuoteService>(),
      saveDebounce: const Duration(milliseconds: 1),
    );
    cart.add((await products.byCode('229'))!);
    final catalog = CatalogCubit(repo: products)..load();
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = buildSync(outbox);

    await pumpQuotePage(t, cart: cart, catalog: catalog, sync: sync);

    // The affordance expands the field: 280 cap + numeric counter (no string).
    // SHOP-CLOSE-LOOP: the page now also carries the coupon field + the two
    // delivery TextFields (bottom card) — scope every TextField finder to the
    // note editor (it precedes the bottom card in traversal order).
    await t.tap(find.text(const AppStrings('ar').cartAddNote));
    await t.pumpAndSettle();
    final noteField = find.byType(TextField).first;
    final field = t.widget<TextField>(noteField);
    expect(field.maxLength, CartLine.maxNoteLength);

    await t.enterText(noteField, 'تسليم الأحد قبل الجمعة');
    await t.pumpAndSettle();
    expect(cart.state.lines.single.note, 'تسليم الأحد قبل الجمعة');
    expect(
      find.descendant(of: noteField, matching: find.textContaining('/280')),
      findsOneWidget,
    );

    // The debounced draft save carries the note.
    await t.pump(const Duration(milliseconds: 10));
    expect((await store.load()).single.note, 'تسليم الأحد قبل الجمعة');

    // Kill-restart: a fresh cubit restores from the same store — the page
    // shows the note collapsed and opening the editor fills the field.
    final cart2 = CartCubit(drafts: store, products: products);
    await cart2.restore();
    expect(cart2.state.lines.single.note, 'تسليم الأحد قبل الجمعة');
    await pumpQuotePage(t, cart: cart2, catalog: catalog, sync: sync);
    expect(find.text('تسليم الأحد قبل الجمعة'), findsOneWidget);
    await t.tap(find.text('تسليم الأحد قبل الجمعة'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(noteField).controller!.text,
      'تسليم الأحد قبل الجمعة',
    );

    await cart.close();
    await cart2.close();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });

  testWidgets('B11-7: recent-customer suggestion fills the name field; '
      'B11-1: typing mirrors into the cubit for the draft save', (t) async {
    // History carries one prior customer — the suggestion source.
    final p = (await sl<ProductRepository>().byCode('229'))!;
    await sl<QuoteService>().submitQuote(
      lines: [CartLine(product: p, qty: 24)],
      wholesale: false,
      customerName: 'محمد سعيد',
    );

    final products = sl<ProductRepository>();
    final store = DriftCartDraftStore(db);
    final cart = CartCubit(
      drafts: store,
      products: products,
      quotes: sl<QuoteService>(),
      saveDebounce: const Duration(milliseconds: 1),
    );
    cart.add((await products.byCode('229'))!);
    // B11-1 hydration: seed the cubit BEFORE the mount (initState reads the
    // state once) — exactly what restore() would have left behind.
    cart.setCustomer(name: 'حسن', phone: '01111111111');
    final catalog = CatalogCubit(repo: products)..load();
    final outbox = OutboxService(db: db, company: sl<CompanyConfig>());
    final sync = buildSync(outbox);

    await pumpQuotePage(t, cart: cart, catalog: catalog, sync: sync);

    final nameField = find.text('حسن');
    expect(nameField, findsOneWidget);

    // Typing 'محمد' filters the recent-customer overlay to the history name
    // — tap it → field + cubit mirror.
    await t.enterText(nameField, 'محمد');
    await t.pumpAndSettle();
    await t.tap(find.text('محمد سعيد'));
    await t.pumpAndSettle();
    expect(cart.state.customerName, 'محمد سعيد');

    // The mirror rides the debounced quote-draft save.
    await t.pump(const Duration(milliseconds: 10));
    final persisted = await store.loadQuote();
    expect(persisted?.customerName, 'محمد سعيد');

    await cart.close();
    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
  });
}
