import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:app_settings/app_settings.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/voice_search_cubit.dart';
import 'package:shop_app/features/catalog/services/voice_search_recognizer.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/most_ordered.dart';
import 'package:shop_app/features/quote/services/most_ordered_query.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/domain/pricing.dart';
import 'package:shop_app/shared/data/recent_searches_store.dart';
import 'package:shop_app/shared/locale/locale_cubit.dart';

part '../widgets/catalog_app_bar_cart.dart';
part '../widgets/catalog_tier_switch_card.dart';
part '../widgets/catalog_search_header.dart';
part '../widgets/catalog_voice_strip.dart';
part '../widgets/catalog_filter_controls.dart';
part '../widgets/catalog_empty_results.dart';
part '../widgets/catalog_product_grid.dart';
part '../widgets/catalog_skeleton_grid.dart';
part '../widgets/catalog_most_ordered_row.dart';

/// Shop catalog: 6 category chips + product grid + search + instant
/// retail/wholesale switch. Card tap `push`es the detail screen, [+] adds to
/// the quote cart, the AppBar cart button `push`es the quote page.
///
/// TASK 34-P6: the former 236-line build is split into the private widgets
/// below — no behavior change. TASK 34-P3: search keystrokes are debounced
/// 250ms (each keystroke used to re-filter 53 rows + rebuild the grid live).
class ShopCatalogPage extends StatefulWidget {
  const ShopCatalogPage({
    super.key,
    this.coachMarkStore,
    this.voiceRecognizer,
    this.recentSearchesStore,
  });

  /// T1: injectable for widget tests; null = the real SharedPreferences-
  /// backed store (fail-closed when unavailable).
  final CoachMarkStore? coachMarkStore;

  /// T3: injectable for widget tests; null = the real platform recognizer.
  /// Voice search is catalog-only, so its cubit is page-local (the shell
  /// providers are for cross-page state).
  final VoiceSearchRecognizer Function()? voiceRecognizer;

  /// CATALOG-UX round 7: injectable for widget tests; null = the real
  /// SharedPreferences-backed store (fail-closed when unavailable).
  final RecentSearchesStore? recentSearchesStore;

  @override
  State<ShopCatalogPage> createState() => _ShopCatalogPageState();
}

/// T1: the catalog's coach-mark id — namespaced `<app>.<feature>`; becomes
/// the prefs key `adawy_coach_mark.shop.categorySwitcher`.
const _kCategorySwitcherMarkId = 'shop.categorySwitcher';

class _ShopCatalogPageState extends State<ShopCatalogPage> {
  // TASK 33-S1: controlled field so the empty-state's clear-filters action
  // can empty the visible text too — an uncontrolled TextField would keep
  // the dead query on screen while the grid restores behind it.
  final _searchController = TextEditingController();

  // TASK 34-P3: the keystroke lands in the field immediately (the clear
  // suffix listens to the controller), but the CUBIT filter waits 250ms so
  // fast typing filters once, not per character.
  Timer? _searchDebounce;

  // CATALOG-UX round 3: owned controller for the shelf — a filter change
  // (category/sort/query) jumps back to the top so the user sees the new
  // shelf from its head, not from wherever the old scroll landed.
  final _scrollController = ScrollController();

  void _onSearchChanged(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 250),
      // CATALOG-UX round 7: the COMMITTED query joins the recent-searches
      // chips (cubit + store captured before the awaits).
      () async {
        final cubit = context.read<CatalogCubit>();
        final store =
            widget.recentSearchesStore ?? const SharedPrefsRecentSearchesStore();
        cubit.search(q);
        if (q.trim().isEmpty) return;
        await store.record(q);
        final list = await store.read();
        if (!mounted) return;
        setState(() => _recent = list);
      },
    );
  }

  /// CATALOG-UX round 7: the persisted recent searches, newest first.
  List<String> _recent = const [];

  RecentSearchesStore get _recentStore =>
      widget.recentSearchesStore ?? const SharedPrefsRecentSearchesStore();

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final list = await _recentStore.read();
    if (!mounted || list.isEmpty) return;
    setState(() => _recent = list);
  }

  /// CATALOG-UX round 7: a recent chip fills the field and runs the SAME
  /// debounced path (so it lands in the cubit + re-records to the front).
  void _useRecent(String q) {
    _searchController.text = q;
    _searchController.selection = TextSelection.collapsed(offset: q.length);
    _onSearchChanged(q);
  }

  /// Clear actions bypass the debounce: the user asked for a clean slate —
  /// cancel the pending keystroke and clear now.
  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    _searchController.clear();
    context.read<CatalogCubit>().search('');
  }

  /// CATALOG-UX round 3: the scan entry. Round 4 turned the scan into a
  /// SESSION (codes land in the cart inside the scan page itself) — this
  /// call is now just the push; nothing is adopted back into the search.
  Future<void> _scanCode() => context.push('/home/scan');

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocProvider<VoiceSearchCubit>(
      create: (_) => VoiceSearchCubit(
        recognizer: widget.voiceRecognizer ?? SpeechToTextRecognizer.new,
      ),
      // UX2: drawer-vs-sidebar is a WINDOW decision — resolved from the
      // LAYOUT surface via LayoutBuilder (the grid re-resolves its columns
      // from the same constraints inside the slivers; MediaQuery lags the
      // actual surface in widget tests).
      child: LayoutBuilder(
        builder: (context, constraints) {
          final window = AppBreakpoints.windowOf(constraints.maxWidth);
          final drawer = window == WindowSize.tablet;
          final sidebar = window == WindowSize.desktop;
          return Scaffold(
            appBar: AdawyAppBar(
              title: str.shopTitle,
              showBack: false,
              actions: [
                // UX2: tablet hosts the category filters in the endDrawer —
                // the tune button is the only affordance (mobile keeps the
                // inline chips; desktop gets the 280px sidebar instead).
                if (drawer)
                  Builder(
                    builder: (drawerContext) => IconButton(
                      tooltip: str.shopFilters,
                      onPressed: () =>
                          Scaffold.of(drawerContext).openEndDrawer(),
                      icon: Icon(
                        Icons.tune_rounded,
                        semanticLabel: str.shopFilters,
                      ),
                    ),
                  ),
                // CATALOG-UX round 4: AR/EN switch — flips MaterialApp's
                // locale (every context.str + the RTL direction rebuild),
                // persists.
                IconButton(
                  tooltip: str.langToggle,
                  onPressed: () => context.read<LocaleCubit>().toggle(),
                  icon: Text(
                    str.langToggle,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const _CartAppBarAction(),
              ],
            ),
            // UX2: tablet's filter placement — the SAME chips widget the
            // mobile shelf renders inline, hosted in the endDrawer (pack
            // precedent).
            endDrawer: drawer
                ? Drawer(
                    child: SafeArea(child: _CatalogFilterPanel(inPanel: true)),
                  )
                : null,
            // UX2: desktop's filter placement — a permanent 280px sidebar
            // next to the shelf (grid keeps its local 4-column resolution).
            body: sidebar
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(
                        width: 280,
                        child: _CatalogFilterPanel(inPanel: true),
                      ),
                      VerticalDivider(
                        width: 1,
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      Expanded(child: _shelf(window)),
                    ],
                  )
                : _shelf(window),
          );
        },
      ),
    );
  }

  /// UX2: the whole scrollable shelf — inline on mobile/tablet, beside the
  /// permanent 280px sidebar on desktop. T3: recognized words ride the
  /// EXISTING typed-search path — fill the controlled field and hand off to
  /// the same debounced _onSearchChanged. Empty words (no match / cleared
  /// session) = silent no-op: the field and the query are never touched.
  Widget _shelf(WindowSize window) {
    final str = context.str;
    return BlocListener<VoiceSearchCubit, VoiceSearchState>(
          listenWhen: (a, b) => a.words != b.words,
          listener: (context, vs) {
            if (vs.words.isEmpty) return;
            _searchController.text = vs.words;
            _searchController.selection = TextSelection.collapsed(
              offset: vs.words.length,
            );
            _onSearchChanged(vs.words);
          },
          // CATALOG-UX round 3: any filter change (category/sort/query)
          // resets the scroll to the head — the new shelf is read from its
          // start, never from a stale offset. jumpTo (not animate) so the
          // reset is instant and paging can't fire mid-flight.
          child: BlocListener<CatalogCubit, CatalogState>(
            listenWhen: (a, b) =>
                a.category != b.category ||
                a.sort != b.sort ||
                a.query != b.query,
            listener: (context, s) {
              if (_scrollController.hasClients) {
                _scrollController.jumpTo(0);
              }
            },
            child: BlocBuilder<CatalogCubit, CatalogState>(
              builder: (context, s) {
                final cubit = context.read<CatalogCubit>();
                final tt = Theme.of(context).textTheme;
                if (s.status == CatalogStatus.loading ||
                    s.status == CatalogStatus.initial) {
                  // TASK 1 pilot: skeleton grid mirroring the real 2/3/4 layout
                  // instead of a bare spinner.
                  return const _CatalogSkeletonGrid();
                }
                if (s.status == CatalogStatus.failure) {
                  return Center(
                    child: FilledButton.tonal(
                      onPressed: cubit.load,
                      child: Text(str.retry),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => context.read<SyncCubit>().pullCatalog(
                    onPulled: context.read<CatalogCubit>().load,
                  ),
                  child: NotificationListener<ScrollEndNotification>(
                    // PAGING (2026-10-06): reaching the bottom reveals the next
                    // 20. extentAfter>0 makes mid-list scroll-ends no-ops, and
                    // at the end loadMore itself is a no-op — so a last page
                    // shorter than the viewport can retrigger harmlessly.
                    onNotification: (n) {
                      if (n.metrics.extentAfter == 0 &&
                          s.shownCount < s.visible.length) {
                        cubit.loadMore();
                      }
                      return false;
                    },
                    child: CustomScrollView(
                      controller: _scrollController,
                      slivers: [
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: SyncBanner(),
                          ),
                        ),
                        // CATALOG-UX round 6: the search field stays PINNED
                        // under the app bar — with a shelf that only grows,
                        // losing the filter entry mid-scroll is the #1
                        // friction. Opaque scheme.surface so the list never
                        // ghosts through; tier/chips/sort keep scrolling.
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _SearchHeaderDelegate(
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            onClear: _clearSearch,
                            onScan: _scanCode,
                          ),
                        ),
                        // CATALOG-UX round 7: recent searches — visible only
                        // while the field is empty; a tap replays the SAME
                        // debounced path (chip re-records to the front).
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _searchController,
                          builder: (context, value, _) {
                            final scheme = Theme.of(context).colorScheme;
                            final tt = Theme.of(context).textTheme;
                            return SliverToBoxAdapter(
                              child: value.text.isEmpty && _recent.isNotEmpty
                                ? SizedBox(
                                    height: 40,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      padding:
                                          const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.lg,
                                        vertical: AppSpacing.xs,
                                      ),
                                      children: [
                                        Center(
                                          child: Text(
                                            str.recentSearches,
                                            style: tt.labelSmall?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        for (final q in _recent)
                                          Padding(
                                            padding:
                                                const EdgeInsetsDirectional.only(
                                              end: AppSpacing.sm,
                                            ),
                                            child: ActionChip(
                                              label: Text(q, maxLines: 1),
                                              onPressed: () => _useRecent(q),
                                            ),
                                          ),
                                      ],
                                    ),
                                  )
                                : const SizedBox.shrink(),
                            );
                          },
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: Column(
                              children: [
                                _TierSwitchCard(
                                  wholesale: s.wholesale,
                                  onToggle: cubit.toggleWholesale,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                // T3: live session feedback — listening / denied
                                // (rationale + open-settings) / error. Shrinks
                                // away in idle so the layout is byte-identical to
                                // before.
                                const _VoiceSearchStrip(),
                                const SizedBox(height: AppSpacing.sm),
                                // T1: shows-once hint pointing at the category row.
                                // UX2: the inline chips are the MOBILE
                                // placement only — tablet hosts them in the
                                // endDrawer, desktop in the 280px sidebar.
                                if (window == WindowSize.mobile) ...[
                                  AdawyCoachMark(
                                    markId: _kCategorySwitcherMarkId,
                                    message: str.shopCoachCategorySwitcher,
                                    store: widget.coachMarkStore,
                                    child: _CategoryChips(
                                      categories: s.categories,
                                      selected: s.category,
                                      // CATALOG-UX round 2: per-category counts
                                      // (data) ride the chip labels.
                                      counts: cubit.categoryCounts,
                                      onPick: cubit.pickCategory,
                                    ),
                                  ),
                                  // CATALOG-UX: the sort entry rides under the
                                  // chips — a local recompute, never a reload.
                                  const SizedBox(height: AppSpacing.xs),
                                ],
                                _SortBar(sort: s.sort, onPick: cubit.setSort),
                                const SizedBox(height: AppSpacing.sm),
                              ],
                            ),
                          ),
                        ),
                        // CATALOG-UX round 10 (B10-4): most-ordered —
                        // mined from the quote history, one tap from the
                        // shelf top. Hidden while a search is active so
                        // results stay clean; hidden entirely when the
                        // worker has no history yet.
                        if (s.query.isEmpty)
                          SliverToBoxAdapter(
                            child: _MostOrderedRow(
                              onOpen: (p) =>
                                  context.push('/home/product/${p.code}'),
                            ),
                          ),
                        // TASK 33-S1: zero search hits (or an empty shelf) must be
                        // guided, not a blank void under live chips.
                        // CATALOG-UX round 7: the query echoes back — the
                        // worker sees WHAT found nothing.
                        if (s.visible.isEmpty)
                          SliverToBoxAdapter(
                            child: _EmptyResults(
                              query: s.query,
                              onClearFilters: () {
                                _clearSearch();
                                cubit.pickCategory('');
                              },
                            ),
                          ),
                        // PAGING: the grid draws the revealed prefix of the
                        // filtered list, not the whole shelf.
                        _ProductGrid(
                          products: s.visible.take(s.shownCount).toList(),
                          strategy: s.strategy,
                          wholesaleTier: s.wholesale,
                          // CATALOG-UX round 2: the query rides to the card
                          // for the in-name highlight.
                          query: s.query,
                        ),
                        // CATALOG-UX: the whole filtered shelf is on screen —
                        // close the infinite scroll with an honest end line
                        // (count is data; empty state handled above).
                        if (s.visible.isNotEmpty &&
                            s.shownCount >= s.visible.length)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                              child: Center(
                                child: Text(
                                  str.shelfEnd(s.visible.length),
                                  style: tt.labelSmall?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
  }
}
