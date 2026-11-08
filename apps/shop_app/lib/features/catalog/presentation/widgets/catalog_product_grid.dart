part of '../pages/catalog_page.dart';

/// The product grid: 2/3/4 columns stretching with the grid's LOCAL width
/// (responsive standard), staggered fade capped at 10.
class _ProductGrid extends StatelessWidget {
  /// The FULL filtered shelf  the shown prefix caps at [shownCount]
  /// inside the delegate (P-5: the page passes the lists through instead
  /// of re-slicing per emit).
  final List<Product> products;

  /// PAGING: how many of [products] the grid may draw this pass.
  final int shownCount;
  final PriceStrategy strategy;

  /// The browsed tier  the card uses it to decide whether the wholesale
  /// price hint is an advertisement (retail) or noise (wholesale mode).
  final bool wholesaleTier;

  /// CATALOG-UX round 2: the live search query for the in-name highlight.
  final String query;

  const _ProductGrid({
    required this.products,
    required this.shownCount,
    required this.strategy,
    required this.wholesaleTier,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      sliver: SliverLayoutBuilder(
        builder: (_, constraints) {
          // SHOP-W4B1 (identity): the §7.2 hairline grid  NO gaps, cells
          // touch and share 1 px lines. Every cell (card) draws its end+
          // bottom hairline; the grid's START rule is carried by the
          // start-most column's cells (identityStartRule) and the grid's
          // bottom edge is the last row's own bottom border  interior
          // lines never double. The aspect drops 0.70 → 0.58 because the
          // identity card is taller (fixed square photo + 16-padded body);
          // 0.58 is the AHEM-safe minimum  a tighter cell shrinks the
          // square via the card's Expanded+Align photo slot, never
          // overflows. Flag OFF → today's 10/10/0.70, byte-identical.
          final delegate = adawyGridDelegate(
            constraints.crossAxisExtent,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 4,
            mainAxisSpacing: shopIdentity ? 0 : 10,
            crossAxisSpacing: shopIdentity ? 0 : 10,
            childAspectRatio: shopIdentity ? 0.58 : 0.70,
          );
          final columns =
              (delegate as SliverGridDelegateWithFixedCrossAxisCount)
                  .crossAxisCount;
          return SliverGrid(
            gridDelegate: delegate,
            delegate: SliverChildBuilderDelegate(
              (ctx, idx) {
                // P-5: idx never reaches past the shown prefix (childCount
                // below)  the full list is read in place, zero re-allocation.
                final p = products[idx];
                // 6.6: stagger capped at 10  uncapped (idx*40ms) held the last
                // card ~2s on 53 rows for no benefit.
                return ProductCard(
                      product: p,
                      strategy: strategy,
                      wholesaleTier: wholesaleTier,
                      query: query,
                      identityStartRule: shopIdentity && idx % columns == 0,
                      onTap: () => ctx.push('/home/product/${p.code}'),
                      // FIX-WAVE E-1: add() lands qty 1 — below every item's
                      // B2B floor, so the line blocked the quote submit. The
                      // card floors at minQty (the scan-session precedent,
                      // scan_page _onCode / reorder's clamp).
                      // E4-PERLINE: the browsed tier stamps the line
                      // CONCRETELY at add time (B3) — the grid's [wholesaleTier]
                      // IS the global tier (the page passes s.wholesale).
                      onAdd: () {
                        ctx.read<CartCubit>().addQty(
                          p,
                          p.minQty,
                          tier: wholesaleTier
                              ? QuoteTier.wholesale
                              : QuoteTier.retail,
                        );
                        // TOAST wave (2026-11-08): the card's add used to be
                        // haptic-only, so a tap that landed looked identical
                        // to one that missed. The action jumps to the cart tab.
                        showAppToast(
                          ctx,
                          ctx.str.cartAdded,
                          tone: AppToastTone.success,
                          actionLabel: ctx.str.cartView,
                          onAction: () => ctx.go('/home/cart'),
                        );
                      },
                    )
                    .animate(delay: (idx.clamp(0, 10) * 40).ms)
                    .fadeIn(duration: 300.ms);
              },
              childCount: products.length < shownCount
                  ? products.length
                  : shownCount,
            ),
          );
        },
      ),
    );
  }
}
