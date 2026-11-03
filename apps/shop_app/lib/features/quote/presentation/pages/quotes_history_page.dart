import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/repository_contracts.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/notifications/presentation/widgets/notifications_bell.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/services/quote_csv.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_share.dart';
import 'package:shop_app/features/quote/services/reorder.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/utils/search_highlight.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';
import 'package:shop_app/shared/widgets/shop_price_text.dart';

part '../widgets/quotes_history_widgets.dart';
part '../widgets/quotes_history_cards.dart';

/// SHOP-W4B5 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// TASK SHOP-RECEIPT (audit option B  client-only): the list of locally
/// persisted quotes (newest first). Each row shows its date, the
/// submission-tier total (inferred from the stored snapshot sum  see
/// [isWholesaleTier]) and the outbox sync badge; tapping pushes the receipt.
///
/// SHOP-SLIM-2: decomposed into private widgets (content / status chips /
/// window chips / group scroll view / history card) following the existing
/// [_HistoryRow]/[_MonthHeaderDelegate]/[_StatusChip] pattern. State
/// ownership stays in the State: children receive values + callbacks.
/// Visual tree byte-identical (height-sensitive rows  quote_viewport_test).
///
/// B4b-1: optional constructor injection seam (house ScanPage/scannerBuilder
/// precedent)  production resolves everything via GetIt; tests inject
/// fakes. Repository params are typed to the B4a contracts where they exist.
class QuotesHistoryPage extends StatefulWidget {
  const QuotesHistoryPage({
    super.key,
    this.quoteRepository,
    this.quoteItemRepository,
    this.lifecycleService,
    this.database,
    this.companyConfig,
    this.shelfLoader,
  });

  final QuoteRepositoryContract? quoteRepository;
  final QuoteItemRepositoryContract? quoteItemRepository;
  final QuoteLifecycleService? lifecycleService;
  final AppDatabase? database;
  final CompanyConfig? companyConfig;

  /// IMP-5d (catalog<->quote decoupling): an injected shelf loader wins;
  /// null = today's shell-scoped `CatalogCubit.allProducts()` read
  /// (production default, byte-identical).
  final Future<List<Product>> Function()? shelfLoader;

  @override
  State<QuotesHistoryPage> createState() => _QuotesHistoryPageState();
}

class _QuotesHistoryPageState extends State<QuotesHistoryPage> {
  // SHOP-PERF P1: the history is WINDOWED, not fetch-all. The initial page
  // loads kHistoryPageSize quotes (newest first); older history walks in
  // one page per scroll-end via [_loadEarlier]  the composite
  // `(createdAt, id)` cursor keeps same-millisecond ties from skipping or
  // duplicating rows across boundaries (sync pull cursor lesson). Page size
  // mirrors CatalogCubit.kPageSize (the app's only other paging precedent).
  static const int kHistoryPageSize = 20;

  // CQ-03: future hoisted out of build  theme/locale rebuilds must not
  // re-fire the queries. Non-final ONLY for the QUOTES-LIFECYCLE swap below
  // (still one explicit assignment per event, never re-fired by rebuilds).
  late Future<List<_HistoryRow>> _rows = _loadInitial();

  // SHOP-PERF P1: window state. `_loadedRows` accumulates every fetched
  // page; the cursor is the OLDEST loaded quote's (createdAt, id);
  // `_hasEarlier` comes from the limit+1 probe. `_pagesLoaded` lets the
  // lifecycle refresh (initState, fires while the window is still one page
  // deep) re-derive the SAME depth without growing it.
  List<_HistoryRow> _loadedRows = const [];
  int _pagesLoaded = 1;
  bool _hasEarlier = false;
  bool _earlierLoading = false;
  int? _oldestTs;
  String? _oldestId;

  // CATALOG-UX round 3: live filter over the loaded rows  the reference id
  // is the only searchable key a user actually carries (copied off the
  // receipt or a WhatsApp message). Case-insensitive substring on the id.
  final _searchController = TextEditingController();
  String _query = '';

  // B11-9: the keystroke lands in the field immediately, the FILTER waits
  // 250ms (same shape as the catalog shelf  TASK 34-P3) so fast typing
  // re-filters once, not per character (REUSE-W1: shared Debouncer).
  final _searchDebounce = Debouncer();

  /// CATALOG-UX round 6: null = show all statuses.
  QuoteSyncState? _statusFilter;

  /// CATALOG-UX round 9: date window  null = all periods. Orthogonal to
  /// the status filter; both compose in the same where-chain.
  _HistoryWindow? _window;

  /// Round 9: `now` is injectable for the tests.
  final DateTime Function() _now = DateTime.now;

  QuoteRepositoryContract get _quoteRepo =>
      widget.quoteRepository ?? sl<QuoteRepository>();
  QuoteItemRepositoryContract get _quoteItemRepo =>
      widget.quoteItemRepository ?? sl<QuoteItemRepository>();
  QuoteLifecycleService get _lifecycle =>
      widget.lifecycleService ?? sl<QuoteLifecycleService>();
  AppDatabase get _database => widget.database ?? sl<AppDatabase>();
  CompanyConfig get _company => widget.companyConfig ?? sl<CompanyConfig>();

  @override
  void dispose() {
    _searchDebounce.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// B11-9: debounced filter commit (catalog precedent). The clear suffix
  /// bypasses the debounce  the user asked for a clean slate.
  void _onSearchChanged(String v) {
    _searchDebounce.run(() {
      if (mounted) setState(() => _query = v);
    });
  }

  @override
  void initState() {
    super.initState();
    // QUOTES-LIFECYCLE (R3): ONE silent refresh when the page opens,
    // alongside the local load. It persists server lifecycle statuses into
    // the local rows; when it lands, the rows are re-derived so the badges
    // show the real states. Offline/401/no JWT = silent no-op inside the
    // service  no error UI, no new strings.
    unawaited(_refreshLifecycle());
  }

  /// Q-FIX-14: ONE shared window gate covering BOTH `_refreshLifecycle`'s
  /// window reload and `_loadEarlier`'s fetch chain  a pull-to-refresh
  /// during an in-flight earlier-page fetch must not interleave
  /// `_fetchPage` chains (both advance/derive from the SAME
  /// `(createdAt, id)` cursor state). CHOICE (of the brief's two options):
  /// the gated caller NO-OPS  the next pull / scroll-end retries; nothing
  /// queues behind the in-flight chain.
  bool _windowBusy = false;

  Future<void> _refreshLifecycle() async {
    if (_windowBusy) return;
    _windowBusy = true;
    try {
      await _lifecycle.refreshStatuses();
      if (!mounted) return;
      // SHOP-PERF P1: re-derive the CURRENT window depth (one page at open —
      // the refresh never grows the window the user has scrolled to).
      final fresh = await _loadWindow(pages: _pagesLoaded);
      if (!mounted) return;
      // Pre-completed future: FutureBuilder keeps showing the current list for
      // the microtask until the swap  no spinner flash. (Block body: setState
      // forbids a callback that returns a Future  an arrow assignment would.)
      setState(() {
        _loadedRows = fresh;
        _rows = Future<List<_HistoryRow>>.value(fresh);
      });
    } finally {
      _windowBusy = false;
    }
  }

  // TASK 34-P2 (SHOP-PERF P1 revision): ONE windowed page per visit —
  // quotes page (limit+1 has-more probe) + a single `IN` query for ONLY
  // that page's items + one outbox `IN` query, joined in memory. The shelf
  // stays a full read: it is the bounded 53-row catalog every join needs
  // (search names), not the unbounded history the window guards.
  Future<List<_HistoryRow>> _fetchPage({
    int? beforeTs,
    String? beforeId,
  }) async {
    // IMP-5d: an injected shelf loader wins; otherwise the cubit's page
    // reader  captured BEFORE any await (no BuildContext across async gaps).
    final readShelf =
        widget.shelfLoader ?? context.read<CatalogCubit>().allProducts;
    final fetched = await _quoteRepo.page(
      limit: kHistoryPageSize + 1,
      beforeCreatedAtMs: beforeTs,
      beforeId: beforeId,
    );
    final hasMore = fetched.length > kHistoryPageSize;
    final quotes = hasMore ? fetched.sublist(0, kHistoryPageSize) : fetched;
    final itemsByQuote = <String, List<QuoteItem>>{};
    for (final i in await _quoteItemRepo.byQuotes([
      for (final q in quotes) q.id,
    ])) {
      (itemsByQuote[i.quoteId] ??= []).add(i);
    }
    // CATALOG-UX round 4: item NAMES ride the rows so search can match
    // product names too  the id is a cold key a worker rarely remembers.
    // Same join-through-CatalogCubit the receipt uses (never sl directly);
    // quote items reference the LOCAL product id (read-time join, P5).
    final shelf = {for (final p in await readShelf()) p.id: p};
    final syncStates = quotes.isEmpty
        ? const <String, QuoteSyncState>{}
        : await resolveQuoteSyncStates(
            _database,
            _company,
            quotes.map((q) => q.id),
          );
    final rows = <_HistoryRow>[];
    for (final q in quotes) {
      final items = itemsByQuote[q.id] ?? const <QuoteItem>[];
      final snapshotSum = items.fold<double>(
        0,
        (n, i) => n + i.priceSnapshot * i.qty,
      );
      final wholesale = resolveWholesale(
        storedTier: q.tier,
        snapshotSum: snapshotSum,
        totalRetail: q.totalRetail,
        totalWholesale: q.totalWholesale,
      );
      // E4-PERLINE: the item tiers DISAGREE  the mixed pill + the snapshot
      // sum as the row total (the stored quote-level totals describe the
      // submit default, not a mixed cart). All-null legacy rows: never
      // mixed  the inference fallback decides, exactly as today.
      final tierMixed =
          <String>{
            for (final i in items)
              if (i.tier != null) i.tier!,
          }.length >
          1;
      rows.add(
        _HistoryRow(
          quote: q,
          // SHOP-CLIENT (task 2): a server lifecycle status overrides the
          // outbox badge (display-only  see quoteSyncStateForQuote).
          syncState: quoteSyncStateForQuote(
            status: q.status,
            sync: syncStates[q.id] ?? QuoteSyncState.queued,
          ),
          total: tierMixed
              ? snapshotSum
              : (wholesale ? q.totalWholesale : q.totalRetail),
          wholesale: wholesale,
          tierMixed: tierMixed,
          names: [
            for (final i in items) ...[
              ?shelf[i.productId]?.nameAr,
              ?shelf[i.productId]?.nameEn,
            ],
          ],
        ),
      );
    }
    rows.sort((a, b) => b.quote.createdAt.compareTo(a.quote.createdAt));
    // The query already orders newest-first; the page's LAST row is the
    // load-earlier cursor either way.
    if (rows.isNotEmpty) {
      _oldestTs = rows.last.quote.createdAt;
      _oldestId = rows.last.quote.id;
    }
    _hasEarlier = hasMore;
    return rows;
  }

  /// The full CURRENT window: [pages] chained composite-cursor fetches
  /// (or fewer once the history head is reached). Used by the initial load
  /// and the lifecycle refresh; [_loadEarlier] appends instead.
  Future<List<_HistoryRow>> _loadWindow({required int pages}) async {
    _pagesLoaded = pages;
    var rows = await _fetchPage();
    final loaded = [...rows];
    for (var i = 1; i < pages; i++) {
      if (!_hasEarlier) break;
      loaded.addAll(await _fetchPage(beforeTs: _oldestTs, beforeId: _oldestId));
    }
    return loaded;
  }

  Future<List<_HistoryRow>> _loadInitial() => _loadWindow(pages: 1);

  /// SHOP-PERF P1: scroll-end load-earlier  the app's paging precedent is
  /// the catalog shelf (catalog_page.dart NotificationListener:
  /// extentAfter == 0 → loadMore; mid-list scroll-ends are no-ops and the
  /// guard re-trigger is harmless). The group-chat load-earlier BUTTON
  /// (chat_thread_page.dart) needs its own localized tooltip  a new string
  /// is out of scope here, so the scroll trigger carries the affordance.
  /// FILTER TRADEOFF (documented): search/status/date filters run over the
  /// LOADED window only  full-filter-on-server is deferred; the CSV export
  /// still reads the WHOLE history.
  Future<void> _loadEarlier() async {
    // Q-FIX-14: the shared gate  a lifecycle refresh holding the window
    // (or another chain) blocks a second `_fetchPage` chain from racing
    // the cursor.
    if (_earlierLoading || !_hasEarlier || _windowBusy) return;
    final beforeTs = _oldestTs;
    final beforeId = _oldestId;
    if (beforeTs == null || beforeId == null) return;
    _earlierLoading = true;
    _windowBusy = true;
    try {
      final earlier = await _fetchPage(beforeTs: beforeTs, beforeId: beforeId);
      _pagesLoaded++;
      if (!mounted) return;
      setState(() {
        _loadedRows = [..._loadedRows, ...earlier];
        _rows = Future<List<_HistoryRow>>.value(_loadedRows);
      });
    } catch (_) {
      // A failed earlier page keeps the current window (parity with the
      // FutureBuilder's empty-on-error read)  the next scroll-end retries.
      // Q-AUD-15 (PM ruling): the silent catch STAYS  a failure snackbar
      // needs a getter that does not exist (l10n frozen); recorded as
      // MISSING LABELS in the wave report.
    } finally {
      _earlierLoading = false;
      _windowBusy = false;
    }
  }

  /// SHOP-SLIM-2: the scroll-end guard moved VERBATIM out of the old
  /// NotificationListener closure (extentAfter check stays in the widget;
  /// the `_hasEarlier`/`_earlierLoading` flags are State-owned).
  void _maybeLoadEarlier() {
    if (_hasEarlier && !_earlierLoading) {
      unawaited(_loadEarlier());
    }
  }

  /// SHOP-SLIM-2: filter + month grouping, moved VERBATIM out of the old
  /// build (search needle, status/window composition, month-change groups).
  List<({String month, List<_HistoryRow> rows})> _filteredGroups(
    List<_HistoryRow> rows,
    AppStrings str,
  ) {
    final q = _query.trim().toLowerCase();
    final needle = normalizeSearchText(q);
    // Round 9: calendar-day start (local)  quotes submitted today or
    // within the last 7 days. createdAt is wall-clock local.
    final now = _now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 7));
    final windowStart = switch (_window) {
      _HistoryWindow.today => todayStart,
      _HistoryWindow.week => weekStart,
      null => null,
    };
    final filtered = rows
        .where(
          (r) =>
              (_statusFilter == null || r.syncState == _statusFilter) &&
              (windowStart == null ||
                  // Drift column is epoch-ms int (pdfDate precedent).
                  !DateTime.fromMillisecondsSinceEpoch(
                    r.quote.createdAt,
                  ).isBefore(windowStart)) &&
              (needle.isEmpty ||
                  normalizeSearchText(r.quote.id).contains(needle) ||
                  normalizeSearchText(r.names.join(' ')).contains(needle) ||
                  // B10-1: the customer identity is searchable too —
                  // the office finds "the order for عميل فلان" the
                  // same way the worker finds a product name.
                  normalizeSearchText(
                    '${r.quote.customerName ?? ''} '
                    '${r.quote.customerPhone ?? ''}',
                  ).contains(needle)),
        )
        .toList();
    // CATALOG-UX round 10 (B10-2): month-group headers  a growing
    // history reads as calendar blocks. Rows are newest-first, so a
    // month change marks a new group (headers reflect the FILTERED
    // set, never the raw one). B11-9: groups feed the SLIVER tree —
    // each month is one SliverMainAxisGroup whose header is PINNED,
    // so the current month stays visible while its rows scroll.
    final groups = <({String month, List<_HistoryRow> rows})>[];
    for (final r in filtered) {
      final d = DateTime.fromMillisecondsSinceEpoch(r.quote.createdAt);
      final month = str.monthHeader(d.year, d.month);
      if (groups.isEmpty || groups.last.month != month) {
        groups.add((month: month, rows: []));
      }
      groups.last.rows.add(r);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      // CATALOG-UX round 10 (B10-5): CSV export  the whole history (ALL
      // rows, NOT the current filter) as one spreadsheet file.
      appBar: AdawyAppBar(
        title: str.shopQuotesTitle,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        actions: [
          IconButton(
            tooltip: str.exportCsv,
            icon: const Icon(Icons.table_view_rounded),
            onPressed: _exportCsv,
          ),
          // NOTIF N-UI: the shared bell (cubit provided above the router).
          const NotificationsBell(),
        ],
      ),
      body: FutureBuilder<List<_HistoryRow>>(
        future: _rows,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const AdawyLoadingView();
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: AdawyErrorRetryRow(
                message: str.commonErrorTitle,
                actionLabel: str.commonRetry,
                // setState forbids a callback that returns a Future  the
                // arrow assignment handed back the new future and killed
                // every retry tap (R2 defect, caught by the R2 test gate).
                onRetry: () => setState(() {
                  _rows = _loadInitial();
                }),
              ),
            );
          }
          final rows = snap.data ?? const [];
          if (rows.isEmpty) {
            return AdawyEmptyState(
              title: str.shopQuotesEmpty,
              icon: Icons.receipt_long_outlined,
              actionLabel: str.commonEmptyCta,
              onAction: () => context.go('/home'),
            );
          }
          return AdawyContentWidth(
            child: SizedBox(
              width: double.infinity,
              child: _HistoryContent(
                searchController: _searchController,
                queryEmpty: _query.isEmpty,
                onSearchChanged: _onSearchChanged,
                onClearSearch: () {
                  _searchDebounce.cancel();
                  _searchController.clear();
                  setState(() => _query = '');
                },
                statusFilter: _statusFilter,
                onStatusFilter: (s) => setState(() => _statusFilter = s),
                window: _window,
                onWindow: (w) => setState(() => _window = w),
                groups: _filteredGroups(rows, str),
                onRefresh: _refreshLifecycle,
                onScrollEnd: _maybeLoadEarlier,
                onReorder: _reorderFromRow,
                onSharePdf: _shareRowPdf,
              ),
            ),
          );
        },
      ),
    );
  }

  /// CATALOG-UX round 6: row re-order  same shared math as the receipt's
  /// CTA (shelf join through CatalogCubit, floors re-snapped, misses
  /// skipped). Lands on the quote page so the worker reviews before submit.
  /// Everything context-touching is captured BEFORE the repository awaits
  /// (use_build_context_synchronously).
  Future<void> _reorderFromRow(Quote q) async {
    final str = context.str;
    final readShelf =
        widget.shelfLoader ?? context.read<CatalogCubit>().allProducts;
    final cart = context.read<CartCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final items = await _quoteItemRepo.byQuote(q.id);
    final shelf = {for (final p in await readShelf()) p.id: p};
    final lines = reorderQuoteLines(items: items, shelf: shelf);
    for (final l in lines) {
      cart.addQty(l.product, l.qty);
    }
    final added = lines.length;
    if (added == 0) {
      messenger.showSnackBar(SnackBar(content: Text(str.reorderMissing)));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(str.reorderAdded(added))));
    router.push('/home/quote');
  }

  /// CATALOG-UX round 10 (B10-5): export the WHOLE history as CSV —
  /// full shelf join through CatalogCubit (context captured BEFORE the
  /// awaits), same fail-loud snackbar pattern as the row PDF share.
  bool _exportBusy = false;

  Future<void> _exportCsv() async {
    if (_exportBusy) return;
    _exportBusy = true;
    final str = context.str;
    final readShelf =
        widget.shelfLoader ?? context.read<CatalogCubit>().allProducts;
    try {
      final quotes = await _quoteRepo.all();
      final items = await _quoteItemRepo.all();
      final shelf = {for (final p in await readShelf()) p.id: p};
      final csv = await compute(_buildQuotesCsvJob, (
        quotes: quotes,
        items: items,
        products: shelf,
      ));
      if (!mounted) return;
      final ok = await shareQuotesCsvFile(csv, str.exportCsv);
      if (!ok && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(str.exportCsvFail)));
      }
    } catch (_) {
      // Q-FIX-12: a failed read/build surfaces the EXISTING exportCsvFail
      // line (it exists) instead of an unhandled zone error  the retry is
      // one tap away.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(str.exportCsvFail)));
      }
    } finally {
      // Q-FIX-12: the busy flag ALWAYS resets (a throw used to strand the
      // export action dead for the page's lifetime).
      _exportBusy = false;
    }
  }

  /// CATALOG-UX round 7: row PDF share  same shared snapshot builder +
  /// fail-silent file-share as the receipt (quote_share.dart). Snapshot
  /// prices, never live ones. CATALOG-UX round 8: double-tap guard +
  /// failure feedback (the old flow swallowed every miss silently).
  bool _shareBusy = false;

  Future<void> _shareRowPdf(_HistoryRow r) async {
    if (_shareBusy) return;
    _shareBusy = true;
    final str = context.str;
    final readShelf =
        widget.shelfLoader ?? context.read<CatalogCubit>().allProducts;
    try {
      final items = await _quoteItemRepo.byQuote(r.quote.id);
      final shelf = {for (final p in await readShelf()) p.id: p};
      final bytes = await buildQuotePdfFromSnapshot(
        quote: r.quote,
        items: items,
        products: shelf,
        wholesale: r.wholesale,
        mixed: r.tierMixed,
        str: str,
      );
      if (!mounted) return;
      if (bytes == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(str.pdfShareFail)));
        return;
      }
      final ok = await shareQuotePdfFile(bytes, str.quoteShareCover);
      if (!ok && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(str.pdfShareFail)));
      }
    } catch (_) {
      // Q-FIX-13: a failed read/build surfaces the EXISTING pdfShareFail
      // line (the row-share copy that fits) instead of an unhandled zone
      // error.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(str.pdfShareFail)));
      }
    } finally {
      // Q-FIX-13: the busy flag ALWAYS resets.
      _shareBusy = false;
    }
  }
}

/// Q-FIX-15: the CSV build runs OFF the UI isolate  the PDF path's compute
/// seam (quote_pdf.dart, SHOP-PERF P3) is the house precedent: the whole
/// history can be thousands of rows and the RFC-4180 join is pure string
/// work. MUST stay top-level (compute requires it) and pure: rows in, CSV
/// text out  the public [buildQuotesCsv] signature + output are unchanged.
String _buildQuotesCsvJob(
  ({List<Quote> quotes, List<QuoteItem> items, Map<String, Product> products})
  args,
) => buildQuotesCsv(
  quotes: args.quotes,
  items: args.items,
  products: args.products,
);
