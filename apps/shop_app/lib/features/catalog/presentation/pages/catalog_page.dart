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
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// Shop catalog: 6 category chips + product grid + search + instant
/// retail/wholesale switch. Card tap `push`es the detail screen, [+] adds to
/// the quote cart, the AppBar cart button `push`es the quote page.
///
/// TASK 34-P6: the former 236-line build is split into the private widgets
/// below — no behavior change. TASK 34-P3: search keystrokes are debounced
/// 250ms (each keystroke used to re-filter 53 rows + rebuild the grid live).
class ShopCatalogPage extends StatefulWidget {
  const ShopCatalogPage({super.key, this.coachMarkStore, this.voiceRecognizer});

  /// T1: injectable for widget tests; null = the real SharedPreferences-
  /// backed store (fail-closed when unavailable).
  final CoachMarkStore? coachMarkStore;

  /// T3: injectable for widget tests; null = the real platform recognizer.
  /// Voice search is catalog-only, so its cubit is page-local (the shell
  /// providers are for cross-page state).
  final VoiceSearchRecognizer Function()? voiceRecognizer;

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

  void _onSearchChanged(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 250),
      () => context.read<CatalogCubit>().search(q),
    );
  }

  /// Clear actions bypass the debounce: the user asked for a clean slate —
  /// cancel the pending keystroke and clear now.
  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    _searchController.clear();
    context.read<CatalogCubit>().search('');
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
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
          actions: const [_CartAppBarAction()],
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
          child: BlocBuilder<CatalogCubit, CatalogState>(
            builder: (context, s) {
              final cubit = context.read<CatalogCubit>();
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
                child: CustomScrollView(
                  slivers: [
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: SyncBanner(),
                      ),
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
                            // TASK 34-S5: listening to the controller directly —
                            // the clear suffix must appear/disappear with the
                            // visible text, not with a cubit rebuild round-trip.
                            _SearchField(
                              controller: _searchController,
                              onChanged: _onSearchChanged,
                              onClear: _clearSearch,
                            ),
                            // T3: live session feedback — listening / denied
                            // (rationale + open-settings) / error. Shrinks away
                            // in idle so the layout is byte-identical to before.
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
                                onPick: cubit.pickCategory,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                        ),
                      ),
                    ),
                    // TASK 33-S1: zero search hits (or an empty shelf) must be
                    // guided, not a blank void under live chips.
                    if (s.visible.isEmpty)
                      SliverToBoxAdapter(
                        child: _EmptyResults(
                          onClearFilters: () {
                            _clearSearch();
                            cubit.pickCategory('');
                          },
                        ),
                      ),
                    _ProductGrid(products: s.visible, strategy: s.strategy),
                  ],
                ),
              );
            },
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
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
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
class _CategoryChips extends StatelessWidget {
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onPick;

  const _CategoryChips({
    required this.categories,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _chip(context, '', str.all),
          for (final c in categories) _chip(context, c, str.categoryLabel(c)),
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
  final VoidCallback onClearFilters;

  const _EmptyResults({required this.onClearFilters});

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
          Text(str.noResults, textAlign: TextAlign.center, style: tt.bodyLarge),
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

/// The product grid: 2/3/4 columns stretching with the grid's LOCAL width
/// (responsive standard), staggered fade capped at 10.
class _ProductGrid extends StatelessWidget {
  final List<Product> products;
  final PriceStrategy strategy;

  const _ProductGrid({required this.products, required this.strategy});

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      sliver: SliverLayoutBuilder(
        builder: (_, constraints) => SliverGrid(
          gridDelegate: adawyGridDelegate(
            constraints.crossAxisExtent,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.78,
          ),
          delegate: SliverChildBuilderDelegate((ctx, idx) {
            final p = products[idx];
            // 6.6: stagger capped at 10 — uncapped (idx*40ms) held the last
            // card ~2s on 53 rows for no benefit.
            return ProductCard(
                  product: p,
                  strategy: strategy,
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
            childAspectRatio: 0.78,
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
