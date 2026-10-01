import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Shop catalog: 6 category chips + product grid + search + instant
/// retail/wholesale switch. Card tap `push`es the detail screen, [+] adds to
/// the quote cart, the AppBar cart button `push`es the quote page.
class ShopCatalogPage extends StatefulWidget {
  const ShopCatalogPage({super.key});

  @override
  State<ShopCatalogPage> createState() => _ShopCatalogPageState();
}

class _ShopCatalogPageState extends State<ShopCatalogPage> {
  // TASK 33-S1: controlled field so the empty-state's clear-filters action
  // can empty the visible text too — an uncontrolled TextField would keep
  // the dead query on screen while the grid restores behind it.
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final accent = Theme.of(context).brightness == Brightness.dark
        ? scheme.primary
        : scheme.secondary;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.shopTitle,
        showBack: false,
        actions: [
          BlocBuilder<CartCubit, CartState>(
            builder: (context, cart) => IconButton(
              tooltip: str.quoteTitle,
              icon: Badge(
                isLabelVisible: cart.count > 0,
                label: Text('${cart.count}'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              onPressed: () => context.push('/home/quote'),
            ),
          ),
        ],
      ),
      body: BlocBuilder<CatalogCubit, CatalogState>(
        builder: (context, s) {
          final cubit = context.read<CatalogCubit>();
          if (s.status == CatalogStatus.loading ||
              s.status == CatalogStatus.initial) {
            // TASK 1 pilot: skeleton grid mirroring the real 2/3/4 layout
            // instead of a bare spinner.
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
                        GlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: s.wholesale
                                      ? accent.withValues(alpha: 0.14)
                                      : scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.sell_rounded,
                                  size: 20,
                                  color: s.wholesale
                                      ? accent
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  str.wholesale,
                                  style: tt.titleSmall,
                                ),
                              ),
                              Switch(
                                value: s.wholesale,
                                onChanged: cubit.toggleWholesale,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        // TASK 34-S5: listening to the controller directly —
                        // the clear suffix must appear/disappear with the
                        // visible text, not with a cubit rebuild round-trip.
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _searchController,
                          builder: (context, value, _) => TextField(
                            controller: _searchController,
                            onChanged: cubit.search,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: str.search,
                              prefixIcon: const Icon(Icons.search_rounded),
                              // Suffix only when there is something to clear;
                              // semantics via the existing clearFilters string
                              // (the empty state equates query + filters).
                              suffixIcon: value.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: str.clearFilters,
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () {
                                        _searchController.clear();
                                        cubit.search('');
                                      },
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _chip(context, cubit, s, '', str.all),
                              for (final c in s.categories)
                                _chip(
                                  context,
                                  cubit,
                                  s,
                                  c,
                                  str.categoryLabel(c),
                                ),
                            ],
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
                    child: Padding(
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
                            str.noResults,
                            textAlign: TextAlign.center,
                            style: tt.bodyLarge,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.tonal(
                            onPressed: () {
                              _searchController.clear();
                              cubit.search('');
                              cubit.pickCategory('');
                            },
                            child: Text(str.clearFilters),
                          ),
                        ],
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  sliver: SliverLayoutBuilder(
                    builder: (_, constraints) => SliverGrid(
                      // Responsive standard: 2/3/4 columns stretching with
                      // the grid's LOCAL width.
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
                        final p = s.visible[idx];
                        // 6.6: stagger capped at 10 — uncapped (idx*40ms)
                        // held the last card ~2s on 53 rows for no benefit.
                        return ProductCard(
                              product: p,
                              strategy: s.strategy,
                              onTap: () => ctx.push('/home/product/${p.code}'),
                              onAdd: () => ctx.read<CartCubit>().add(p),
                            )
                            .animate(delay: (idx.clamp(0, 10) * 40).ms)
                            .fadeIn(duration: 300.ms);
                      }, childCount: s.visible.length),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    CatalogCubit cubit,
    CatalogState s,
    String key,
    String label,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final sel = s.category == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: sel,
        showCheckmark: false,
        avatar: sel
            ? Icon(Icons.check_rounded, size: 14, color: scheme.onPrimary)
            : null,
          onSelected: (_) => cubit.pickCategory(key),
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
