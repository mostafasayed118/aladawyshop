import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/repository_contracts.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/shared/data/most_ordered.dart';
import 'package:shop_app/shared/data/most_ordered_query.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// B4b-TEST: fake-injection coverage for the optional constructor seams
/// landed on the 5 presentation widgets. Each dependency resolves as
/// `widget.X ?? sl<Concrete>()` (widget.X ALWAYS wins).
///
/// PROOF SHAPE: GetIt is left COMPLETELY EMPTY for the widget under test
/// (`sl.reset()` in setUp, nothing registered)  if the seam ever fell back
/// to `sl<Concrete>()` for an edge the test actually exercises, the getter
/// would throw and the test would fail red. The rendered UI coming from the
/// fakes' data therefore proves the injected fake wins over GetIt.
///
/// Fakes are minimal and file-local; the two B4a contract types
/// (QuoteRepositoryContract / QuoteItemRepositoryContract) are implemented
/// directly, the service classes without contracts (QuoteService,
/// QuoteLifecycleService, ManualConnectivity, MostOrderedQuery) are faked
/// via Dart implicit interfaces. The only real side-along objects are the
/// in-memory Drift databases the sync-state resolvers demand by CONCRETE
/// type (AppDatabase/CompanyConfig are not seams)  memory only, no real
/// paths touched.

const _fakeProduct = Product(
  id: 'fake-product-id',
  companyId: 'supplies',
  code: 'X1',
  nameAr: 'منتج سيم',
  nameEn: 'Seam product',
  category: 'فئة',
  retailPrice: 10,
  unit: 'باكو',
  imagePath: '',
  bestSeller: false,
  minQty: 1,
  qtyMultiple: 1,
  isNew: false,
  updatedAt: 0,
);

Quote _fakeQuote({String id = 'Q-SEAM-1', String? customerName}) => Quote(
  id: id,
  companyId: 'supplies',
  status: 'sent',
  totalRetail: 20,
  totalWholesale: 18,
  customerName: customerName,
  createdAt: DateTime.now().millisecondsSinceEpoch,
);

QuoteItem _fakeItem({required String quoteId, required String productId}) =>
    QuoteItem(
      id: 'fake-item-1',
      companyId: 'supplies',
      quoteId: quoteId,
      productId: productId,
      qty: 2,
      priceSnapshot: 10,
    );

class _FakeQuoteRepository implements QuoteRepositoryContract {
  _FakeQuoteRepository({
    this.byIdResult,
    this.pageResult = const [],
    this.names = const [],
  });
  final Quote? byIdResult;
  final List<Quote> pageResult;
  final List<String> names;

  @override
  Future<List<Quote>> all() async => pageResult;
  @override
  Future<Quote?> byId(String id) async => byIdResult;
  @override
  Future<List<Quote>> page({
    required int limit,
    int? beforeCreatedAtMs,
    String? beforeId,
  }) async => pageResult;
  @override
  Future<List<String>> distinctCustomerNames() async => names;
  @override
  Future<List<String>> recentQuoteIds({required int limit}) async =>
      [for (final q in pageResult) q.id].take(limit).toList();
  @override
  Future<void> writeServerStatuses(Map<String, String> statuses) async {}
}

class _FakeQuoteItemRepository implements QuoteItemRepositoryContract {
  _FakeQuoteItemRepository({
    this.byQuoteResult = const [],
    this.byQuotesResult = const [],
  });
  final List<QuoteItem> byQuoteResult;
  final List<QuoteItem> byQuotesResult;

  @override
  Future<String> add({
    required String quoteId,
    required String productId,
    required int qty,
    required double priceSnapshot,
  }) async => 'fake-item';
  @override
  Future<List<QuoteItem>> byQuote(String quoteId) async => byQuoteResult;
  @override
  Future<List<QuoteItem>> all() async => byQuotesResult;
  @override
  Future<List<QuoteItem>> byQuotes(List<String> quoteIds) async =>
      byQuotesResult;
}

class _FakeLifecycleService implements QuoteLifecycleService {
  int calls = 0;
  @override
  Future<void> refreshStatuses() async => calls++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQuoteService implements QuoteService {
  @override
  Future<String> submitQuote({
    required List<CartLine> lines,
    required bool wholesale,
    String? couponCode,
    String? deliveryAddress,
    String? deliverySlot,
    String? customerName,
    String? customerPhone,
    String? quoteId,
  }) async => 'fake-quote';
  @override
  Future<void> updateQuote({
    required String quoteId,
    String? customerName,
    String? customerPhone,
    String? deliveryAddress,
    String? deliverySlot,
  }) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeManualConnectivity implements ManualConnectivity {
  final List<bool> setOnlineCalls = [];
  @override
  bool get isOnline => true;
  @override
  Stream<bool> get stream => const Stream<bool>.empty();
  @override
  void setOnline(bool value) => setOnlineCalls.add(value);
  @override
  void dispose() {}
}

class _FakeMostOrderedQuery implements MostOrderedQuery {
  _FakeMostOrderedQuery(this.entries);
  final List<MostOrderedEntry> entries;
  @override
  Future<List<MostOrderedEntry>> load({
    required Map<String, Product> shelf,
  }) async => entries;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
  });

  // AdawyAppBar reads context.canPop()  a Router must wrap every page.
  // Providers ride by VALUE and are closed MANUALLY with a flush pump after
  // (house lesson: auto-close cancels Drift streams inside tree disposal and
  // the fake-zone cancel timer trips the !timersPending invariant).
  Widget pageHarness({
    required Widget child,
    required CatalogCubit catalog,
    CartCubit? cart,
    SyncCubit? sync,
  }) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              if (cart != null) BlocProvider.value(value: cart),
              BlocProvider.value(value: catalog),
              if (sync != null) BlocProvider<SyncCubit>.value(value: sync),
              // NOTIF N-UI harness patch: the catalog/history bell's
              // provider (silent fake-backed cubit).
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

  SyncCubit makeSync(AppDatabase db, CompanyConfig company) {
    final outbox = OutboxService(db: db, company: company);
    return SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: ManualConnectivity(),
      productsApply: (_) async {},
    );
  }

  Future<void> unmount(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  }

  testWidgets(
    'B4b-1: QuotesHistoryPage renders the constructor-injected fake repos '
    '(fake wins over GetIt  GetIt is empty)',
    (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final supplies = CompanyConfig('supplies');
      final quote = _fakeQuote(customerName: 'عميل سيم');
      final quoteRepo = _FakeQuoteRepository(pageResult: [quote]);
      final itemRepo = _FakeQuoteItemRepository(
        byQuotesResult: [_fakeItem(quoteId: quote.id, productId: 'p1')],
      );
      final lifecycle = _FakeLifecycleService();

      // Tall viewport: lazy history rows build without drag loops.
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        pageHarness(
          catalog: CatalogCubit(
            repo: ProductRepository(db: db, company: supplies),
          ),
          cart: CartCubit(),
          child: QuotesHistoryPage(
            quoteRepository: quoteRepo,
            quoteItemRepository: itemRepo,
            lifecycleService: lifecycle,
            database: db,
            companyConfig: supplies,
          ),
        ),
      );
      await t.pumpAndSettle();

      // The row IS the fake's data  the id headline and the retail total
      // (snapshot 2 × 10 = 20 = totalRetail → retail tier) come straight
      // from _FakeQuoteRepository.page / _FakeQuoteItemRepository.byQuotes.
      // The customer identity rides the row too (B10-1).
      expect(find.text('Q-SEAM-1'), findsOneWidget);
      expect(find.textContaining('20 ج.م'), findsOneWidget);
      expect(find.textContaining('عميل سيم'), findsOneWidget);
      // The initState lifecycle refresh went through the injected fake.
      expect(lifecycle.calls, 1);

      await unmount(t);
    },
  );

  testWidgets(
    'B4b-2: QuoteReceiptPage renders the constructor-injected fake quote '
    '(fake wins over GetIt  GetIt is empty)',
    (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final supplies = CompanyConfig('supplies');
      final quote = _fakeQuote(id: 'Q-SEAM-2', customerName: 'عميل استلام');
      final quoteRepo = _FakeQuoteRepository(byIdResult: quote);
      final itemRepo = _FakeQuoteItemRepository(
        byQuoteResult: [_fakeItem(quoteId: 'Q-SEAM-2', productId: 'p1')],
      );
      final quoteService = _FakeQuoteService();

      // Tall viewport: the receipt is a lazy ListView  build it all.
      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        pageHarness(
          catalog: CatalogCubit(
            repo: ProductRepository(db: db, company: supplies),
          ),
          cart: CartCubit(),
          child: QuoteReceiptPage(
            quoteId: 'Q-SEAM-2',
            quoteRepository: quoteRepo,
            quoteItemRepository: itemRepo,
            quoteService: quoteService,
            database: db,
            companyConfig: supplies,
          ),
        ),
      );
      await t.pumpAndSettle();

      // The receipt IS the fake's data: reference id + customer identity
      // line + the fake item's snapshot line ('2 × ١٠ ج.م').
      expect(find.text('Q-SEAM-2'), findsOneWidget);
      expect(find.textContaining('عميل استلام'), findsOneWidget);
      expect(find.text('2 × 10'), findsOneWidget);

      await unmount(t);
    },
  );

  testWidgets(
    'B4b-3: quote-page recent-customer suggestions come from the injected '
    'fake repo (fake wins over GetIt  GetIt is empty)',
    (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final supplies = CompanyConfig('supplies');
      final str = const AppStrings('ar');
      final quoteRepo = _FakeQuoteRepository(names: ['محمود سيم', 'محمد سيم']);

      final cart = CartCubit()
        ..add(_fakeProduct)
        ..setQty('X1', 5);
      final sync = makeSync(db, supplies);

      t.view.physicalSize = const Size(1170, 6300);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        pageHarness(
          catalog: CatalogCubit(
            repo: ProductRepository(db: db, company: supplies),
          ),
          cart: cart,
          sync: sync,
          child: QuotePage(quoteRepository: quoteRepo),
        ),
      );
      await t.pumpAndSettle();

      // The cart line renders  the footer with the customer field is up.
      expect(find.textContaining('منتج سيم'), findsOneWidget);

      // Typing opens the RawAutocomplete overlay with the FAKE's distinct
      // names. The local db has ZERO quotes (fresh memory db, no seed), so
      // these names can only come from the injected seam.
      await t.enterText(
        find.widgetWithText(TextField, str.quoteCustomerName),
        'محمود',
      );
      await t.pumpAndSettle();
      expect(find.text('محمود سيم'), findsOneWidget);
      // The needle filters: the other fake name does not match 'محمود'.
      expect(find.text('محمد سيم'), findsNothing);

      await cart.close();
      await sync.close();
      await unmount(t);
    },
  );

  testWidgets(
    'B4b-4: the banner debug switch drives the injected ManualConnectivity '
    'fake (fake wins over GetIt  GetIt is empty)',
    (t) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final supplies = CompanyConfig('supplies');
      final connectivity = _FakeManualConnectivity();
      final cubit = makeSync(db, supplies);

      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: SyncBanner(manualConnectivity: connectivity),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      // Calm state (online, no pending, no errors): the quiet row with the
      // debug-only switch. GetIt holds NO ManualConnectivity, so the
      // switch's onChanged can only reach the injected fake.
      expect(find.byType(GlassCard), findsNothing);
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);

      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(connectivity.setOnlineCalls, [false]);

      await cubit.close();
      await t.pump(const Duration(milliseconds: 200));
      await unmount(t);
    },
  );

  testWidgets('B4b-5: the catalog most-ordered strip routes through the '
      'GetIt-registered MostOrderedQuery fake (private widget getter edge)', (
    t,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);

    // _MostOrderedRow is PRIVATE (part file)  its constructor is
    // unreachable from tests. The seam is exercised through the PUBLIC
    // catalog page: a GetIt-registered fake answers the strip's
    // sl<MostOrderedQuery>() getter edge (registerSingleton +
    // sl.reset() teardown  the suite's GetIt reset pattern).
    // The db carries ZERO quotes, so the real query would render
    // nothing (SizedBox.shrink)  the fake's data proves the edge.
    final p229 = (await ProductRepository(
      db: db,
      company: supplies,
    ).byCode('229'))!;
    sl.registerSingleton<MostOrderedQuery>(
      _FakeMostOrderedQuery([MostOrderedEntry(product: p229, totalQty: 7)]),
    );

    final sync = makeSync(db, supplies);
    // NOTIF N-UI harness patch: the catalog bell's provider (silent,
    // closed before the harness db  addTearDown LIFO).
    final notif = silentCubit(db);
    addTearDown(notif.close);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: CartCubit()),
            BlocProvider.value(
              value: CatalogCubit(
                repo: ProductRepository(db: db, company: supplies),
              )..load(),
            ),
            BlocProvider.value(value: sync),
            // NOTIF N-UI harness patch: the catalog bell's provider
            // (closed before the harness db  addTearDown LIFO).
            BlocProvider.value(value: notif),
          ],
          child: ShopCatalogPage(),
        ),
      ),
    );
    await t.pumpAndSettle();

    // The strip renders the FAKE's entry: header + '×7' (no real history
    // exists to mine  the total can only come from the fake).
    expect(find.text(const AppStrings('ar').mostOrdered), findsOneWidget);
    expect(find.text('×7'), findsOneWidget);

    await sync.close();
    await t.pump(const Duration(milliseconds: 200));
    await unmount(t);
  });
}
