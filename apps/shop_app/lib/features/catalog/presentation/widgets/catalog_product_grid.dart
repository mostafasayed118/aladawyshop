part of '../pages/catalog_page.dart';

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
