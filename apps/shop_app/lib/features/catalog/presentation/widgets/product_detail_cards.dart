part of '../pages/product_detail_page.dart';

/// SHOP-TRIM-2: the price/related-shelf/bottom-bar half of the product
/// detail library — moved verbatim from product_detail_widgets.dart under
/// the 500L cap (AGENTS.md §4 rule 8). Same part library: all classes stay
/// private and no behavior changes.

/// The two-tier price card — verbatim from the old builder's second
/// GlassCard (retail/wholesale rows, cheaper hint, savings, floor hint).
class _DetailPriceCard extends StatelessWidget {
  final Product p;
  final Color accent;
  final bool cheaper;

  const _DetailPriceCard({
    required this.p,
    required this.accent,
    required this.cheaper,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        children: [
          _PriceRow(
            label: str.retail,
            value: p.retailPrice,
            currency: str.egp,
            active: false,
            accent: accent,
          ),
          const Divider(),
          _PriceRow(
            label: str.wholesale,
            value: p.wholesalePrice ?? p.retailPrice,
            currency: str.egp,
            active: cheaper,
            accent: accent,
          ),
          if (cheaper) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              str.wholesaleCheaper,
              style: tt.labelMedium?.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
            // CATALOG-UX round 2: the tier advantage as a number —
            // hidden below 1% (fóil 60/60 stays silent).
            if (p.savingsPercent >= 1)
              Text(
                str.savePercent(p.savingsPercent),
                style: tt.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
          // CATALOG-UX: the B2B order floor finally renders — only
          // when it actually constrains ("min order: 1 pc" on
          // every card is noise).
          if (p.minQty > 1 || p.qtyMultiple > 1) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${str.minOrder('${p.minQty}', str.unitLabel(p.unit))}'
              '${p.qtyMultiple > 1 ? ' • ${str.qtyMultipleOf('${p.qtyMultiple}')}' : ''}',
              style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

/// R3 text-scaling resilience: the label flexes + ellipsizes instead of
/// Spacer (inflated test/AX fonts can't starve it into an overflow), the
/// price line never wraps.
class _PriceRow extends StatelessWidget {
  final String label;
  final double value;
  final String currency;
  final bool active;
  final Color accent;

  const _PriceRow({
    required this.label,
    required this.value,
    required this.currency,
    required this.active,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // UXD2 (SH-4): the label Expanded + unflexed price Row overflowed at
    // high text scale (audit probe: tier labels + prices unreadable @810
    // @2.0 AHEM). Direct Wrap children (quote_footer UXD1 precedent): the
    // run limit applies to each, and a non-fitting price drops to its own
    // full-width run instead of overflowing. Single-run rendering (scale
    // 1.0) keeps label at start + price at end — pixel-identical.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.titleSmall,
        ),
        Text(
          '${formatEgp(value)} $currency',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.titleMedium?.copyWith(
            color: active ? accent : scheme.onSurface,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

/// CATALOG-UX round 2: the same-category shelf — verbatim from the old
/// builder's related FutureBuilder (horizontal 150px cells).
class _RelatedShelf extends StatelessWidget {
  final Future<List<Product>> related;
  final Color accent;

  const _RelatedShelf({required this.related, required this.accent});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return FutureBuilder<List<Product>>(
      future: related,
      builder: (context, rel) {
        final items = rel.data ?? const <Product>[];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(str.relatedTitle, style: tt.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, i) {
                  final r = items[i];
                  final rTint = ProductCard.tintFor(r.categoryCode, scheme);
                  return SizedBox(
                    width: 150,
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: InkWell(
                        onTap: () => context.push('/home/product/${r.code}'),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: AdawyProductImage(
                                  imageUrl: r.imagePath,
                                  fit: BoxFit.cover,
                                  cacheWidth: 200,
                                  errorWidget: (_, _, _) => DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: rTint,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.inventory_2_rounded,
                                      color: scheme.onPrimary,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              str.productName(r.nameAr, r.nameEn),
                              style: tt.labelLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              // R3: the 150px shelf cell is narrow —
                              // the price line must not wrap into
                              // the card under inflated fonts.
                              '${formatEgp(r.retailPrice)} ${str.egp}',
                              style: tt.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The pinned bottom add bar — verbatim from the old builder's
/// bottomNavigationBar (in-cart hint + stepper + CTA). Quantity math
/// flows up to the owning State via callbacks.
class _DetailBottomBar extends StatelessWidget {
  final Product p;
  final int qty;
  final bool canDecrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onAddToCart;

  const _DetailBottomBar({
    required this.p,
    required this.qty,
    required this.canDecrement,
    required this.onDecrement,
    required this.onIncrement,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // CATALOG-UX round 7: "already in the cart" hint — the
            // worker sees the running total for THIS product before
            // adding more. Hidden entirely when it's not in the cart.
            BlocBuilder<CartCubit, CartState>(
              builder: (context, cs) {
                final inCart = cs.lines
                    .where((l) => l.product.id == p.id)
                    .fold(0, (n, l) => n + l.qty);
                if (inCart == 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    str.cartHasItem(inCart),
                    style: tt.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
            Row(
              children: [
                IconButton(
                  tooltip: str.qtyDecrease,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  onPressed: canDecrement ? onDecrement : null,
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$qty',
                      style: tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      str.unitLabel(p.unit),
                      style: tt.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  tooltip: str.qtyIncrease,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  onPressed: onIncrement,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: Text(str.addToQuote),
                    onPressed: onAddToCart,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── SHOP-W4B2: identity builder pieces (SHOP_IDENTITY=true only) ──────────
// (the one-price box lives on _IdentityTierBox.single, the option chips on
// the page root — widgets-part file-length caps, AGENTS.md §4 rule 8)

/// SHOP-W4B2: identity pinned add bar — the §8 QUANTITY step. 56 px stepper
/// (hairline box, mono 18 number ≥80 wide) + MOQ hint + add CTA. The
/// circle-outline glyphs + the pinned placement are test contracts
/// (catalog_page_test:490-495/520) — the website's in-flow stepper would
/// leave them unhittable mid-scroll under the flag-ON run. Floors ride the
/// page State callbacks (same math as the flag-off bar).
class _IdentityBottomBar extends StatelessWidget {
  final Product p;
  final int qty;
  final bool canDecrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onAddToCart;

  const _IdentityBottomBar({
    required this.p,
    required this.qty,
    required this.canDecrement,
    required this.onDecrement,
    required this.onIncrement,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    // The flag-off in-cart hint (same cubit read, identity styling) — watch
    // keeps the bar rebuilding on cart changes like the flag-off BlocBuilder.
    final inCart = context
        .watch<CartCubit>()
        .state
        .lines
        .where((l) => l.product.id == p.id)
        .fold(0, (n, l) => n + l.qty);
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.line)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (inCart > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  str.cartHasItem(inCart),
                  style: TextStyle(
                    fontFamily: bodyFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.signal,
                  ),
                ),
              ),
            Container(
              height: 56,
              decoration: BoxDecoration(border: Border.all(color: c.line)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _stepBtn(
                    Icons.remove_circle_outline_rounded,
                    canDecrement ? onDecrement : null,
                    str.qtyDecrease,
                    c,
                  ),
                  Container(
                    constraints: const BoxConstraints(minWidth: 80),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: BorderDirectional(
                        start: BorderSide(color: c.line),
                        end: BorderSide(color: c.line),
                      ),
                    ),
                    child: Text(
                      '$qty',
                      style: TextStyle(
                        fontFamily: ShopFonts.mono,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: c.ink,
                      ),
                    ),
                  ),
                  _stepBtn(
                    Icons.add_circle_outline_rounded,
                    onIncrement,
                    str.qtyIncrease,
                    c,
                  ),
                ],
              ),
            ),
            // MOQ hint — the EXACT flag-off expression, exactly once (the
            // identity body renders no second copy).
            if (p.minQty > 1 || p.qtyMultiple > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${str.minOrder('${p.minQty}', str.unitLabel(p.unit))}'
                  '${p.qtyMultiple > 1 ? ' • ${str.qtyMultipleOf('${p.qtyMultiple}')}' : ''}',
                  style: TextStyle(
                    fontFamily: bodyFamily,
                    fontSize: 12,
                    color: c.inkMuted,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: Text(str.addToQuote),
                    onPressed: onAddToCart,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepBtn(
    IconData icon,
    VoidCallback? onPressed,
    String tooltip,
    ShopSurfaceColors c,
  ) => SizedBox.square(
    dimension: 56,
    child: IconButton(
      tooltip: tooltip,
      icon: Icon(icon, color: c.ink),
      onPressed: onPressed,
      padding: EdgeInsets.zero,
    ),
  );
}
