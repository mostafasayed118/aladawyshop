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
      child: Scaffold(
        appBar: AdawyAppBar(
          title: str.shopTitle,
          showBack: false,
          actions: [
            // CATALOG-UX round 4: AR/EN switch — flips MaterialApp's locale
            // (every context.str + the RTL direction rebuild), persists.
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
        // T3: recognized words ride the EXISTING typed-search path — fill the
        // controlled field and hand off to the same debounced _onSearchChanged.
        // Empty words (no match / cleared session) = silent no-op: the field
        // and the query are never touched.
        body: BlocListener<VoiceSearchCubit, VoiceSearchState>(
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
        ),
      ),
    );
  }
}

/// AppBar cart entry: badge count over a `push`ed quote page.
class _CartAppBarAction extends StatelessWidget {
  const _CartAppBarAction();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) => IconButton(
        tooltip: str.quoteTitle,
        icon: Badge(
          isLabelVisible: cart.count > 0,
          label: Text('${cart.count}'),
          child: const Icon(Icons.shopping_cart_outlined),
        ),
        onPressed: () => context.push('/home/quote'),
      ),
    );
  }
}

/// Instant retail/wholesale switch — the tier source for the whole app
/// (quote page chips + totals follow it).
class _TierSwitchCard extends StatelessWidget {
  final bool wholesale;
  final ValueChanged<bool> onToggle;

  const _TierSwitchCard({required this.wholesale, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final accent = Theme.of(context).brightness == Brightness.dark
        ? scheme.primary
        : scheme.secondary;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: wholesale
                  ? accent.withValues(alpha: 0.14)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.sell_rounded,
              size: 20,
              color: wholesale ? accent : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(str.wholesale, style: tt.titleSmall)),
          Switch(value: wholesale, onChanged: onToggle),
        ],
      ),
    );
  }
}

/// Search field with the clear suffix (S-5): the suffix tracks the raw
/// controller text; the query itself arrives debounced via [onChanged].
/// CATALOG-UX round 6: pinned search header — fixed extent (M3 field 56 +
/// 4px breathing top and bottom), opaque surface. The field itself fills
/// the SizedBox, so theme density changes can't overflow the header.
class _SearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onScan;

  static const double _fieldHeight = 56;

  const _SearchHeaderDelegate({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  @override
  double get maxExtent => _fieldHeight + 8;

  @override
  double get minExtent => maxExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: SizedBox(
          height: _fieldHeight,
          child: _SearchField(
            controller: controller,
            onChanged: onChanged,
            onClear: onClear,
            onScan: onScan,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SearchHeaderDelegate oldDelegate) =>
      oldDelegate.controller != controller;
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  /// CATALOG-UX round 3: the barcode-scan entry beside the mic.
  final VoidCallback onScan;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: str.search,
          prefixIcon: const Icon(Icons.search_rounded),
          // T3: the mic is ALWAYS visible (voice is an entry, never a
          // blocker); the clear suffix still only appears with text.
          // Semantics via the existing clearFilters string (the empty state
          // equates query + filters).
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  tooltip: str.clearFilters,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClear,
                ),
              IconButton(
                tooltip: str.scanTitle,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                onPressed: onScan,
              ),
              const _VoiceButton(),
            ],
          ),
        ),
      ),
    );
  }
}

/// T3: the mic entry — toggles a voice session; primary-tinted while
/// listening so the live state is visible at the entry point itself.
class _VoiceButton extends StatelessWidget {
  const _VoiceButton();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<VoiceSearchCubit, VoiceSearchState>(
      builder: (context, vs) {
        final listening = vs.status == VoiceSearchStatus.listening;
        return IconButton(
          tooltip: str.voiceSearchHint,
          icon: Icon(
            listening ? Icons.mic_rounded : Icons.mic_none_rounded,
            color: listening ? Theme.of(context).colorScheme.primary : null,
          ),
          onPressed: () => context.read<VoiceSearchCubit>().toggle(),
        );
      },
    );
  }
}

/// T3: inline feedback under the search field. Idle shrinks to nothing so
/// the layout matches the pre-voice page exactly; denied explains WHY and
/// offers the OS settings hop (the only way out of a denied mic).
class _VoiceSearchStrip extends StatelessWidget {
  const _VoiceSearchStrip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final str = context.str;
    return BlocBuilder<VoiceSearchCubit, VoiceSearchState>(
      builder: (context, vs) => switch (vs.status) {
        VoiceSearchStatus.idle => const SizedBox.shrink(),
        VoiceSearchStatus.listening => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Icon(Icons.graphic_eq_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  str.voiceSearchListening,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
        VoiceSearchStatus.denied => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Icon(Icons.mic_off_rounded, size: 18, color: scheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  str.voiceSearchDenied,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              TextButton(
                onPressed: AppSettings.openAppSettings,
                child: Text(str.voiceSearchOpenSettings),
              ),
            ],
          ),
        ),
        VoiceSearchStatus.error => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 18, color: scheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  str.voiceSearchError,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}

/// The 6 category chips ('' = all), horizontal scroll, 44px tall row.
/// CATALOG-UX round 2: each chip carries its product count — the shopper
/// sees the shelf size before picking.
class _CategoryChips extends StatelessWidget {
  final List<String> categories;
  final Map<String, int> counts;
  final String selected;
  final ValueChanged<String> onPick;

  const _CategoryChips({
    required this.categories,
    required this.counts,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final allCount = counts.values.fold(0, (a, b) => a + b);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _chip(context, '', '${str.all} ($allCount)'),
          for (final c in categories)
            _chip(context, c, '${str.categoryLabel(c)} (${counts[c] ?? 0})'),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String key, String label) {
    final scheme = Theme.of(context).colorScheme;
    final sel = selected == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: sel,
        showCheckmark: false,
        avatar: sel
            ? Icon(Icons.check_rounded, size: 14, color: scheme.onPrimary)
            : null,
        onSelected: (_) => onPick(key),
      ),
    );
  }
}

/// Zero search hits (or an empty shelf): guided clear, never a blank void.
class _EmptyResults extends StatelessWidget {
  /// CATALOG-UX round 7: non-empty = the search-aware copy echoes the
  /// query back; null/empty keeps the generic shelf-empty copy.
  final String query;
  final VoidCallback onClearFilters;

  const _EmptyResults({this.query = '', required this.onClearFilters});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 56,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            query.trim().isEmpty ? str.noResults : str.searchNoResultsFor(query.trim()),
            textAlign: TextAlign.center,
            style: tt.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonal(
            onPressed: onClearFilters,
            child: Text(str.clearFilters),
          ),
        ],
      ),
    );
  }
}

/// CATALOG-UX: the shelf sort — a compact menu anchored to the current
/// choice (check marks it). Picking recomputes locally via [onPick] and
/// resets paging; the menu closes on selection.
class _SortBar extends StatelessWidget {
  final CatalogSort sort;
  final ValueChanged<CatalogSort> onPick;

  const _SortBar({required this.sort, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    String label(CatalogSort s) => switch (s) {
      CatalogSort.defaultOrder => str.sortDefault,
      CatalogSort.priceAsc => str.sortPriceAsc,
      CatalogSort.priceDesc => str.sortPriceDesc,
      CatalogSort.bestSellers => str.sortBestSellers,
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: MenuAnchor(
        menuChildren: [
          for (final s in CatalogSort.values)
            MenuItemButton(
              leadingIcon: s == sort
                  ? const Icon(Icons.check_rounded, size: 18)
                  : null,
              onPressed: () => onPick(s),
              child: Text(label(s)),
            ),
        ],
        builder: (context, controller, child) => TextButton.icon(
          onPressed: controller.open,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            textStyle: tt.labelLarge,
          ),
          icon: const Icon(Icons.sort_rounded, size: 18),
          label: Text(label(sort)),
        ),
      ),
    );
  }
}

/// The product grid: 2/3/4 columns stretching with the grid's LOCAL width
/// (responsive standard), staggered fade capped at 10.
class _ProductGrid extends StatelessWidget {
  final List<Product> products;
  final PriceStrategy strategy;

  /// The browsed tier — the card uses it to decide whether the wholesale
  /// price hint is an advertisement (retail) or noise (wholesale mode).
  final bool wholesaleTier;

  /// CATALOG-UX round 2: the live search query for the in-name highlight.
  final String query;

  const _ProductGrid({
    required this.products,
    required this.strategy,
    required this.wholesaleTier,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      sliver: SliverLayoutBuilder(
        builder: (_, constraints) => SliverGrid(
          // 2026-10-06: 0.78 -> 0.70. With Cairo's natural (taller) line
          // heights, the old 0.78 cells left the photo block squeezed to
          // nothing and the name/code/price text visually stacked on
          // themselves; the extra height feeds the Flexible photo first.
          gridDelegate: adawyGridDelegate(
            constraints.crossAxisExtent,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.70,
          ),
          delegate: SliverChildBuilderDelegate((ctx, idx) {
            final p = products[idx];
            // 6.6: stagger capped at 10 — uncapped (idx*40ms) held the last
            // card ~2s on 53 rows for no benefit.
            return ProductCard(
                  product: p,
                  strategy: strategy,
                  wholesaleTier: wholesaleTier,
                  query: query,
                  onTap: () => ctx.push('/home/product/${p.code}'),
                  onAdd: () => ctx.read<CartCubit>().add(p),
                )
                .animate(delay: (idx.clamp(0, 10) * 40).ms)
                .fadeIn(duration: 300.ms);
          }, childCount: products.length),
        ),
      ),
    );
  }
}

/// TASK 1 pilot skeleton: the real 2/3/4 layout with placeholder cards.
class _CatalogSkeletonGrid extends StatelessWidget {
  const _CatalogSkeletonGrid();

  @override
  Widget build(BuildContext context) {
    return AdawySkeleton(
      child: LayoutBuilder(
        builder: (_, constraints) => GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: adawyGridDelegate(
            constraints.maxWidth,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.70,
          ),
          itemCount: 6,
          itemBuilder: (_, _) => const _CatalogSkeletonCard(),
        ),
      ),
    );
  }
}

/// Placeholder card for the catalog skeleton pilot — plain containers only
/// (no text, so nothing hardcoded); [AdawySkeleton] shades them while
/// loading, and the surface color shows in tests with the gate disabled.
class _CatalogSkeletonCard extends StatelessWidget {
  const _CatalogSkeletonCard();

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ColoredBox(color: surface)),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 14, color: surface),
                const SizedBox(height: 6),
                FractionallySizedBox(
                  widthFactor: 0.6,
                  child: Container(height: 12, color: surface),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// CATALOG-UX round 10 (B10-4): the "most ordered" strip — top-3 products
/// mined from the quote history (read-time join through CatalogCubit).
/// The future is computed ONCE per State (rebuilds never re-query); a
/// history-less worker sees nothing (SizedBox.shrink).
class _MostOrderedRow extends StatefulWidget {
  final void Function(Product p) onOpen;

  const _MostOrderedRow({required this.onOpen});

  @override
  State<_MostOrderedRow> createState() => _MostOrderedRowState();
}

class _MostOrderedRowState extends State<_MostOrderedRow> {
  Future<List<MostOrderedEntry>>? _future;

  Future<List<MostOrderedEntry>> _load() async {
    // Capture the cubit BEFORE any await (no BuildContext across gaps).
    final catalog = context.read<CatalogCubit>();
    // SHOP-PERF P4: the quote-history orchestration moved behind the
    // MostOrderedQuery seam (quote/services — pages never touch the quote
    // repositories directly, TASK 34-P5 rule). The shelf join stays the
    // sanctioned CatalogCubit read.
    final shelf = {for (final p in await catalog.allProducts()) p.id: p};
    // B11-4: cancelled + >30-day-old quotes no longer shape the row.
    return sl<MostOrderedQuery>().load(shelf: shelf);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<MostOrderedEntry>>(
      future: _future ??= _load(),
      builder: (context, snap) {
        final entries = snap.data ?? const <MostOrderedEntry>[];
        if (entries.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                str.mostOrdered,
                style: tt.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => widget.onOpen(e.product),
                      child: SizedBox(
                        width: 92,
                        child: Column(
                          children: [
                            SizedBox(
                              height: 72,
                              width: 72,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: AdawyProductImage(
                                  imageUrl: e.product.imagePath,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            // maxLines:1 — AHEM wrap-starvation family.
                            Text(
                              str.productName(
                                e.product.nameAr,
                                e.product.nameEn,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.labelSmall,
                            ),
                            Text(
                              '×${e.totalQty}',
                              style: tt.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
