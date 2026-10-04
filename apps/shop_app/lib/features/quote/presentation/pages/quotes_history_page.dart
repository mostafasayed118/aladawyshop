import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/services/quote_csv.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_share.dart';
import 'package:shop_app/features/quote/services/reorder.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/utils/search_highlight.dart';

/// TASK SHOP-RECEIPT (audit option B — client-only): the list of locally
/// persisted quotes (newest first). Each row shows its date, the
/// submission-tier total (inferred from the stored snapshot sum — see
/// [isWholesaleTier]) and the outbox sync badge; tapping pushes the receipt.
///
/// SHOP-SLIM-2: decomposed into private widgets (content / status chips /
/// window chips / group scroll view / history card) following the existing
/// [_HistoryRow]/[_MonthHeaderDelegate]/[_StatusChip] pattern. State
/// ownership stays in the State: children receive values + callbacks.
/// Visual tree byte-identical (height-sensitive rows — quote_viewport_test).
class QuotesHistoryPage extends StatefulWidget {
  const QuotesHistoryPage({super.key});

  @override
  State<QuotesHistoryPage> createState() => _QuotesHistoryPageState();
}

class _QuotesHistoryPageState extends State<QuotesHistoryPage> {
  // SHOP-PERF P1: the history is WINDOWED, not fetch-all. The initial page
  // loads kHistoryPageSize quotes (newest first); older history walks in
  // one page per scroll-end via [_loadEarlier] — the composite
  // `(createdAt, id)` cursor keeps same-millisecond ties from skipping or
  // duplicating rows across boundaries (sync pull cursor lesson). Page size
  // mirrors CatalogCubit.kPageSize (the app's only other paging precedent).
  static const int kHistoryPageSize = 20;

  // CQ-03: future hoisted out of build — theme/locale rebuilds must not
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

  // CATALOG-UX round 3: live filter over the loaded rows — the reference id
  // is the only searchable key a user actually carries (copied off the
  // receipt or a WhatsApp message). Case-insensitive substring on the id.
  final _searchController = TextEditingController();
  String _query = '';

  // B11-9: the keystroke lands in the field immediately, the FILTER waits
  // 250ms (same shape as the catalog shelf — TASK 34-P3) so fast typing
  // re-filters once, not per character.
  Timer? _searchDebounce;

  /// CATALOG-UX round 6: null = show all statuses.
  QuoteSyncState? _statusFilter;

  /// CATALOG-UX round 9: date window — null = all periods. Orthogonal to
  /// the status filter; both compose in the same where-chain.
  _HistoryWindow? _window;

  /// Round 9: `now` is injectable for the tests.
  final DateTime Function() _now = DateTime.now;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// B11-9: debounced filter commit (catalog precedent). The clear suffix
  /// bypasses the debounce — the user asked for a clean slate.
  void _onSearchChanged(String v) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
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
    // service — no error UI, no new strings.
    unawaited(_refreshLifecycle());
  }

  Future<void> _refreshLifecycle() async {
    await sl<QuoteLifecycleService>().refreshStatuses();
    if (!mounted) return;
    // SHOP-PERF P1: re-derive the CURRENT window depth (one page at open —
    // the refresh never grows the window the user has scrolled to).
    final fresh = await _loadWindow(pages: _pagesLoaded);
    if (!mounted) return;
    // Pre-completed future: FutureBuilder keeps showing the current list for
    // the microtask until the swap — no spinner flash. (Block body: setState
    // forbids a callback that returns a Future — an arrow assignment would.)
    setState(() {
      _loadedRows = fresh;
      _rows = Future<List<_HistoryRow>>.value(fresh);
    });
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
    // Capture the cubit BEFORE any await (no BuildContext across async gaps).
    final catalog = context.read<CatalogCubit>();
    final fetched = await sl<QuoteRepository>().page(
      limit: kHistoryPageSize + 1,
      beforeCreatedAtMs: beforeTs,
      beforeId: beforeId,
    );
    final hasMore = fetched.length > kHistoryPageSize;
    final quotes = hasMore ? fetched.sublist(0, kHistoryPageSize) : fetched;
    final itemsByQuote = <String, List<QuoteItem>>{};
    for (final i in await sl<QuoteItemRepository>().byQuotes([
      for (final q in quotes) q.id,
    ])) {
      (itemsByQuote[i.quoteId] ??= []).add(i);
    }
    // CATALOG-UX round 4: item NAMES ride the rows so search can match
    // product names too — the id is a cold key a worker rarely remembers.
    // Same join-through-CatalogCubit the receipt uses (never sl directly);
    // quote items reference the LOCAL product id (read-time join, P5).
    final shelf = {for (final p in await catalog.allProducts()) p.id: p};
    final syncStates = quotes.isEmpty
        ? const <String, QuoteSyncState>{}
        : await resolveQuoteSyncStates(
            sl<AppDatabase>(),
            sl<CompanyConfig>(),
            quotes.map((q) => q.id),
          );
    final rows = <_HistoryRow>[];
    for (final q in quotes) {
      final items = itemsByQuote[q.id] ?? const <QuoteItem>[];
      final snapshotSum = items.fold<double>(
        0,
        (n, i) => n + i.priceSnapshot * i.qty,
      );
      final wholesale = isWholesaleTier(
        snapshotSum: snapshotSum,
        totalRetail: q.totalRetail,
        totalWholesale: q.totalWholesale,
      );
      rows.add(
        _HistoryRow(
          quote: q,
          // SHOP-CLIENT (task 2): a server lifecycle status overrides the
          // outbox badge (display-only — see quoteSyncStateForQuote).
          syncState: quoteSyncStateForQuote(
            status: q.status,
            sync: syncStates[q.id] ?? QuoteSyncState.queued,
          ),
          total: wholesale ? q.totalWholesale : q.totalRetail,
          wholesale: wholesale,
          // Both names per item — EN queries match too.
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

  /// SHOP-PERF P1: scroll-end load-earlier — the app's paging precedent is
  /// the catalog shelf (catalog_page.dart NotificationListener:
  /// extentAfter == 0 → loadMore; mid-list scroll-ends are no-ops and the
  /// guard re-trigger is harmless). The group-chat load-earlier BUTTON
  /// (chat_thread_page.dart) needs its own localized tooltip — a new string
  /// is out of scope here, so the scroll trigger carries the affordance.
  /// FILTER TRADEOFF (documented): search/status/date filters run over the
  /// LOADED window only — full-filter-on-server is deferred; the CSV export
  /// still reads the WHOLE history.
  Future<void> _loadEarlier() async {
    if (_earlierLoading || !_hasEarlier) return;
    final beforeTs = _oldestTs;
    final beforeId = _oldestId;
    if (beforeTs == null || beforeId == null) return;
    _earlierLoading = true;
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
      // FutureBuilder's empty-on-error read) — the next scroll-end retries.
    } finally {
      _earlierLoading = false;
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
    // Round 9: calendar-day start (local) — quotes submitted today or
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
                  normalizeSearchText(
                    r.names.join(' '),
                  ).contains(needle) ||
                  // B10-1: the customer identity is searchable too —
                  // the office finds "the order for عميل فلان" the
                  // same way the worker finds a product name.
                  normalizeSearchText(
                    '${r.quote.customerName ?? ''} '
                    '${r.quote.customerPhone ?? ''}',
                  ).contains(needle)),
        )
        .toList();
    // CATALOG-UX round 10 (B10-2): month-group headers — a growing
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
      // CATALOG-UX round 10 (B10-5): CSV export — the whole history (ALL
      // rows, NOT the current filter) as one spreadsheet file.
      appBar: AdawyAppBar(
        title: str.shopQuotesTitle,
        actions: [
          IconButton(
            tooltip: str.exportCsv,
            icon: const Icon(Icons.table_view_rounded),
            onPressed: _exportCsv,
          ),
        ],
      ),
      body: FutureBuilder<List<_HistoryRow>>(
        future: _rows,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: AdawyErrorRetryRow(
                message: str.commonErrorTitle,
                actionLabel: str.commonRetry,
                // setState forbids a callback that returns a Future — the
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
          return _HistoryContent(
            searchController: _searchController,
            queryEmpty: _query.isEmpty,
            onSearchChanged: _onSearchChanged,
            onClearSearch: () {
              _searchDebounce?.cancel();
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
          );
        },
      ),
    );
  }

  /// CATALOG-UX round 6: row re-order — same shared math as the receipt's
  /// CTA (shelf join through CatalogCubit, floors re-snapped, misses
  /// skipped). Lands on the quote page so the worker reviews before submit.
  /// Everything context-touching is captured BEFORE the repository awaits
  /// (use_build_context_synchronously).
  Future<void> _reorderFromRow(Quote q) async {
    final str = context.str;
    final catalog = context.read<CatalogCubit>();
    final cart = context.read<CartCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final items = await sl<QuoteItemRepository>().byQuote(q.id);
    final shelf = {for (final p in await catalog.allProducts()) p.id: p};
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
    final catalog = context.read<CatalogCubit>();
    final quotes = await sl<QuoteRepository>().all();
    final items = await sl<QuoteItemRepository>().all();
    final shelf = {for (final p in await catalog.allProducts()) p.id: p};
    final csv = buildQuotesCsv(quotes: quotes, items: items, products: shelf);
    _exportBusy = false;
    if (!mounted) return;
    final ok = await shareQuotesCsvFile(csv, str.exportCsv);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(str.exportCsvFail)));
    }
  }

  /// CATALOG-UX round 7: row PDF share — same shared snapshot builder +
  /// fail-silent file-share as the receipt (quote_share.dart). Snapshot
  /// prices, never live ones. CATALOG-UX round 8: double-tap guard +
  /// failure feedback (the old flow swallowed every miss silently).
  bool _shareBusy = false;

  Future<void> _shareRowPdf(_HistoryRow r) async {
    if (_shareBusy) return;
    _shareBusy = true;
    final str = context.str;
    final catalog = context.read<CatalogCubit>();
    final items = await sl<QuoteItemRepository>().byQuote(r.quote.id);
    final shelf = {for (final p in await catalog.allProducts()) p.id: p};
    final bytes = await buildQuotePdfFromSnapshot(
      quote: r.quote,
      items: items,
      products: shelf,
      wholesale: r.wholesale,
      str: str,
    );
    _shareBusy = false;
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
  }
}

/// SHOP-SLIM-2: the loaded history body — search field, the two chip rows,
/// and the month-grouped scroll view. All filter state lives in the owning
/// State; every change flows up through callbacks.
class _HistoryContent extends StatelessWidget {
  final TextEditingController searchController;
  final bool queryEmpty;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final QuoteSyncState? statusFilter;
  final ValueChanged<QuoteSyncState?> onStatusFilter;
  final _HistoryWindow? window;
  final ValueChanged<_HistoryWindow?> onWindow;
  final List<({String month, List<_HistoryRow> rows})> groups;
  final Future<void> Function() onRefresh;
  final VoidCallback onScrollEnd;
  final void Function(Quote quote) onReorder;
  final void Function(_HistoryRow row) onSharePdf;

  const _HistoryContent({
    required this.searchController,
    required this.queryEmpty,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.statusFilter,
    required this.onStatusFilter,
    required this.window,
    required this.onWindow,
    required this.groups,
    required this.onRefresh,
    required this.onScrollEnd,
    required this.onReorder,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            0,
          ),
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: str.searchQuotes,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: queryEmpty
                  ? null
                  : IconButton(
                      tooltip: str.clearFilters,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onClearSearch,
                    ),
            ),
          ),
        ),
        // CATALOG-UX round 6: status filter chips — the history only
        // grows; the failed/syncing slices are one tap away. Chip
        // labels share the badge copy (quoteSyncLabel) so the two
        // never diverge.
        _HistoryStatusChips(
          selected: statusFilter,
          onSelect: onStatusFilter,
        ),
        // CATALOG-UX round 9: date-window chips — the history only
        // grows; today's/this-week's orders become one tap away.
        // Distinct copy (historyAnytime) so no label collision with
        // the status row's historyAll.
        _HistoryWindowChips(
          selected: window,
          onSelect: onWindow,
        ),
        Expanded(
          child: groups.isEmpty
            ? AdawyEmptyState(
                title: str.shopNoResults,
                icon: Icons.search_off_rounded,
              )
            : _HistoryScrollView(
                groups: groups,
                onRefresh: onRefresh,
                onScrollEnd: onScrollEnd,
                onReorder: onReorder,
                onSharePdf: onSharePdf,
              ),
        ),
      ],
    );
  }
}

/// CATALOG-UX round 6: the status filter chip row — verbatim from the old
/// build (historyAll + one chip per QuoteSyncState).
class _HistoryStatusChips extends StatelessWidget {
  final QuoteSyncState? selected;
  final ValueChanged<QuoteSyncState?> onSelect;

  const _HistoryStatusChips({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xs,
        ),
        children: [
          _StatusChip(
            label: str.historyAll,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final s in QuoteSyncState.values)
            _StatusChip(
              label: quoteSyncLabel(s, str),
              selected: selected == s,
              onTap: () => onSelect(s),
            ),
        ],
      ),
    );
  }
}

/// CATALOG-UX round 9: the date-window chip row — verbatim from the old
/// build (historyAnytime/today/week).
class _HistoryWindowChips extends StatelessWidget {
  final _HistoryWindow? selected;
  final ValueChanged<_HistoryWindow?> onSelect;

  const _HistoryWindowChips({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xs,
        ),
        children: [
          _StatusChip(
            label: str.historyAnytime,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          _StatusChip(
            label: str.historyToday,
            selected: selected == _HistoryWindow.today,
            onTap: () => onSelect(_HistoryWindow.today),
          ),
          _StatusChip(
            label: str.historyWeek,
            selected: selected == _HistoryWindow.week,
            onTap: () => onSelect(_HistoryWindow.week),
          ),
        ],
      ),
    );
  }
}

/// The month-grouped sliver tree — verbatim from the old build's
/// RefreshIndicator + NotificationListener + CustomScrollView.
class _HistoryScrollView extends StatelessWidget {
  final List<({String month, List<_HistoryRow> rows})> groups;
  final Future<void> Function() onRefresh;
  final VoidCallback onScrollEnd;
  final void Function(Quote quote) onReorder;
  final void Function(_HistoryRow row) onSharePdf;

  const _HistoryScrollView({
    required this.groups,
    required this.onRefresh,
    required this.onScrollEnd,
    required this.onReorder,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return RefreshIndicator(
      // SHOP-R1: pull-to-refresh rides the EXISTING refresh
      // action — the QUOTES-LIFECYCLE silent refresh path
      // (statuses re-read + the current window re-derived).
      // AlwaysScrollable so a short history still accepts
      // the pull. (The catalog shelf is already wired —
      // catalog_page.dart RefreshIndicator → pullCatalog.)
      onRefresh: onRefresh,
      child: NotificationListener<ScrollEndNotification>(
        // SHOP-PERF P1: scroll-end load-earlier (catalog
        // loadMore precedent). extentAfter > 0 makes
        // mid-list scroll-ends no-ops; past the head
        // _hasEarlier is false and the fetch is a no-op —
        // a short last page can retrigger harmlessly.
        onNotification: (n) {
          if (n.metrics.extentAfter == 0) onScrollEnd();
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                0,
              ),
            ),
            for (final (:month, :rows) in groups) ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                sliver: SliverPersistentHeader(
                  pinned: true,
                  delegate: _MonthHeaderDelegate(
                    label: month,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.sm,
                  AppSpacing.xl,
                  AppSpacing.sm,
                ),
                sliver: SliverList.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) => _HistoryCard(
                    r: rows[i],
                    onReorder: () => onReorder(rows[i].quote),
                    onSharePdf: () => onSharePdf(rows[i]),
                  ),
                ),
              ),
            ],
            const SliverPadding(
              padding: EdgeInsets.only(bottom: AppSpacing.xl),
            ),
          ],
        ),
      ),
    );
  }
}

/// CATALOG-UX round 6: the history row card (was the State's `_row`
/// method) — extracted verbatim; reorder + PDF share flow UP to the owning
/// State via callbacks. Height-sensitive: every Text keeps its exact
/// maxLines/overflow (AHEM wrap-starvation lesson — quote_viewport_test
/// probes render boxes).
class _HistoryCard extends StatelessWidget {
  final _HistoryRow r;
  final VoidCallback onReorder;
  final VoidCallback onSharePdf;

  const _HistoryCard({
    required this.r,
    required this.onReorder,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // UI-KIT-R1 adoption: localized EGP money (Arabic-Indic digits + ج.م
    // suffix in AR, "EGP" prefix in EN) replaces the bare number + token.
    final currency = AppCurrency(
      Localizations.localeOf(context).languageCode == 'ar'
          ? AppCurrencyLocale.ar
          : AppCurrencyLocale.en,
    );
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/home/quotes/${r.quote.id}'),
        // CATALOG-UX round 9: long-press copies the reference id — the key
        // a worker carries to WhatsApp/paper without opening the receipt.
        // Fire-and-forget write (never await — see receipt copy note).
        onLongPress: () {
          unawaited(Clipboard.setData(ClipboardData(text: r.quote.id)));
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(str.quoteIdCopied)));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatQuoteDate(str.pdfDate, r.quote.createdAt),
                      // maxLines:1 — the AHEM test font renders every char
                      // at full width, squeezing this Expanded to ~20px and
                      // wrapping the date into ~24 lines (row height 476px,
                      // rows sliding out of the lazy viewport). Real fonts
                      // fit one line; a genuinely narrow screen ellipsizes.
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall,
                    ),
                    // CATALOG-UX round 3: the reference id rides the row —
                    // it is what the search field matches.
                    Text(
                      r.quote.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    // CATALOG-UX round 7: the shelf names ride the row (data
                    // was already there for the search) — the worker tells
                    // orders apart without opening the receipt. First names
                    // only; a genuinely long list ellipsizes.
                    if (r.names.isNotEmpty)
                      Text(
                        r.names.join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    // B11-2: the customer identity rides the row too (same
                    // labelSmall/onSurfaceVariant family) — WHO it was for,
                    // without opening the receipt. MaxLines:1 — the AHEM
                    // wrap-starvation lesson applies to every row Text.
                    if (r.quote.customerName != null ||
                        r.quote.customerPhone != null)
                      Text(
                        '${str.pdfCustomer}: '
                        '${[?r.quote.customerName, ?r.quote.customerPhone].join(' • ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    // CATALOG-UX round 8: the tier rides the row — a mixed
                    // retail/wholesale history tells apart without opening
                    // the receipt.
                    if (r.wholesale)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            str.wholesale,
                            style: tt.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              QuoteSyncBadge(state: r.syncState),
              const SizedBox(width: AppSpacing.sm),
              // Flexible+ellipsis: the trailing icon adds ~48px of unflexed
              // width — an unflexed total starves the Expanded under the
              // AHEM test font (same wrap-starvation family as the date).
              Flexible(
                child: Text(
                  currency.format(r.total),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              // CATALOG-UX round 6: one-tap re-order straight from the row —
              // the repeated weekly order skips the receipt hop entirely.
              IconButton(
                tooltip: str.reorder,
                icon: const Icon(Icons.replay_rounded),
                onPressed: onReorder,
              ),
              // CATALOG-UX round 7: share the row's PDF straight from the
              // list — the weekly WhatsApp order never opens the receipt.
              IconButton(
                tooltip: str.pdfShare,
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: onSharePdf,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow {
  final Quote quote;
  final QuoteSyncState syncState;
  final double total;
  final bool wholesale;

  /// CATALOG-UX round 4: the shelf names of the quote's items (AR + EN) —
  /// what the search field matches besides the reference id.
  final List<String> names;

  const _HistoryRow({
    required this.quote,
    required this.syncState,
    required this.total,
    required this.wholesale,
    this.names = const [],
  });
}

/// CATALOG-UX round 9: date-window presets for the history chips.
enum _HistoryWindow { today, week }

/// B11-9: the pinned month header — floats above its month's rows while
/// they scroll (SliverPersistentHeaderDelegate, pinned: true). Opaque
/// surface background so the rows passing under it stay readable.
class _MonthHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String label;
  final TextStyle? style;

  const _MonthHeaderDelegate({required this.label, required this.style});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }

  @override
  double get maxExtent => 36;

  @override
  double get minExtent => 36;

  @override
  bool shouldRebuild(_MonthHeaderDelegate oldDelegate) =>
      oldDelegate.label != label || oldDelegate.style != style;
}

/// CATALOG-UX round 6: a history status filter chip — choice-chip look on
/// scheme containers (hard rule 2: no hardcoded colors).
class _StatusChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        // B9-5: 48dp-class touch target — the 44px rows were a ~34px tap.
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurface,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
