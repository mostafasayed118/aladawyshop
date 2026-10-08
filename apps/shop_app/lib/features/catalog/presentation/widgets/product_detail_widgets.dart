part of '../pages/product_detail_page.dart';

/// CATALOG-UX round 4: the loading skeleton — verbatim from the old builder's
/// wait branch (photo block + title + price card recipe).
class _DetailSkeleton extends StatelessWidget {
  final String title;

  const _DetailSkeleton({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AdawyAppBar(title: title),
      body: AdawySkeleton(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FractionallySizedBox(
              widthFactor: 0.6,
              child: Container(
                height: 18,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FractionallySizedBox(
              widthFactor: 0.4,
              child: Container(
                height: 12,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              height: 120,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ],
        ),
      ),
    );
  }
}

/// TASK 34-S16: unknown store code — the old body rendered only the
/// raw code string: not localized, no way back. The CTA pops to the
/// catalog the page was pushed from; go('/home') covers the
/// deep-link case where the stack is empty.
class _DetailNotFound extends StatelessWidget {
  final String title;
  final String code;

  const _DetailNotFound({required this.title, required this.code});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: title),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 56,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              str.shopNoResults,
              style: tt.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '#$code',
              style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.tonal(
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
              child: Text(str.back),
            ),
          ],
        ),
      ),
    );
  }
}

/// The loaded branch: scaffold + scrollable body + pinned add bar. All
/// interaction flows back up to the owning State via callbacks.
class _DetailLoaded extends StatelessWidget {
  final Product p;
  final Color accent;
  final bool cheaper;
  final int qty;
  final Future<List<Product>> related;
  final bool canDecrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onAddToCart;
  final VoidCallback onOpenViewer;
  final VoidCallback onShare;

  const _DetailLoaded({
    required this.p,
    required this.accent,
    required this.cheaper,
    required this.qty,
    required this.related,
    required this.canDecrement,
    required this.onDecrement,
    required this.onIncrement,
    required this.onAddToCart,
    required this.onOpenViewer,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    // SHOP-W4B2: identity branch first — flag OFF falls through to today's
    // scaffold untouched (byte-identical rendering). The identity page owns
    // its scaffold + the page-local tier/option state (see [_IdentityPage]).
    if (_shopIdentity) {
      return _IdentityPage(
        p: p,
        qty: qty,
        related: related,
        canDecrement: canDecrement,
        onDecrement: onDecrement,
        onIncrement: onIncrement,
        onAddToCart: onAddToCart,
        onOpenViewer: onOpenViewer,
        onShare: onShare,
      );
    }
    return Scaffold(
      appBar: AdawyAppBar(
        title: context.str.productName(p.nameAr, p.nameEn),
        // CATALOG-UX round 2: the salesman's forward — the OS share
        // sheet carries the item as text (name + code + retail price).
        actions: [
          IconButton(
            tooltip: context.str.productShare,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: onShare,
          ),
        ],
      ),
      // UX1b: the scroll body caps at 1440 on wide — Scaffold, AppBar and
      // the pinned bottomNavigationBar CTA stay full-width by design.
      body: AdawyContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            _DetailHeaderCard(
              p: p,
              accent: accent,
              onOpenViewer: onOpenViewer,
            ).animate().fadeIn().slideY(begin: 0.06, end: 0),
            const SizedBox(height: AppSpacing.md),
            _DetailPriceCard(p: p, accent: accent, cheaper: cheaper),
            const SizedBox(height: AppSpacing.md),
            // CATALOG-UX round 2: same-category shelf — one hop deeper
            // without a new search; hidden when the item is alone in its
            // category (or the deep-link repo hit failed).
            _RelatedShelf(related: related, accent: accent),
          ],
        ),
      ),
      // CATALOG-UX round 3: the add bar is PINNED — stepper + CTA ride
      // bottomNavigationBar so they stay reachable while the description
      // and related shelf scroll. Compact stepper (qty over unit) so the
      // AHEM test font never squeezes the CTA label into overflow.
      bottomNavigationBar: _DetailBottomBar(
        p: p,
        qty: qty,
        canDecrement: canDecrement,
        onDecrement: onDecrement,
        onIncrement: onIncrement,
        onAddToCart: onAddToCart,
      ),
    );
  }
}

/// The photo + name + badges + description card — verbatim from the old
/// builder's first GlassCard (hero recipe, tap-to-zoom, badges, description).
class _DetailHeaderCard extends StatelessWidget {
  final Product p;
  final Color accent;
  final VoidCallback onOpenViewer;

  const _DetailHeaderCard({
    required this.p,
    required this.accent,
    required this.onOpenViewer,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final tint = ProductCard.tintFor(p.categoryCode, scheme);
    return GlassCard(
      highlight: true,
      child: Column(
        children: [
          // CATALOG-UX: the photo earns the hero treatment — square,
          // same recipe as the shelf card, capped at 420 so a
          // tablet/desktop window doesn't render a giant poster;
          // the Hero flight lands on a real hero, not a thumbnail.
          // R3: the Hero wraps ONLY the image (tag scheme
          // 'shop-product-<code>', see ProductCard.heroTag) — the
          // tap/pinch wrappers stay outside the flight.
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AspectRatio(
                aspectRatio: 1,
                // CATALOG-UX round 2: pinch-zoom on the photo
                // (3x, no pan at scale 1 so the page scroll
                // keeps winning vertical drags).
                // CATALOG-UX round 6: a TAP opens the fullscreen
                // viewer — pinch on a 300px square is fiddly;
                // the real inspection happens full-screen.
                child: GestureDetector(
                  onTap: onOpenViewer,
                  child: InteractiveViewer(
                    panEnabled: false,
                    minScale: 1,
                    maxScale: 3,
                    child: Hero(
                      tag: ProductCard.heroTag(p.code),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: AdawyProductImage(
                          imageUrl: p.imagePath,
                          fit: BoxFit.cover,
                          // Bundled real shelf imagery (D1); the
                          // gradient fallback moves INTO the
                          // errorWidget (R3) so the hero child is
                          // the image alone.
                          errorWidget: (_, _, _) => DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: tint,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Icon(
                              // SHOP-CLIENT micro-fix: token, not
                              // Colors.white (hard rule 2) — the
                              // gradient is scheme roles.
                              Icons.inventory_2_rounded,
                              color: scheme.onPrimary,
                              size: 40,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ).animate().scale(duration: 450.ms, curve: Curves.easeOutBack),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            str.productName(p.nameAr, p.nameEn),
            style: tt.titleLarge,
            textAlign: TextAlign.center,
          ),
          Text(
            '#${p.code} • ${str.categoryLabel(p.category)} • ${str.unitLabel(p.unit)}',
            style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          if (p.bestSeller || p.isNew || p.isWholesaleItem) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              alignment: WrapAlignment.center,
              children: [
                if (p.bestSeller)
                  Text(
                    str.bestSeller,
                    style: tt.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (p.isNew)
                  Text(
                    str.newItem,
                    style: tt.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (p.isWholesaleItem)
                  Text(
                    str.wholesaleItem,
                    style: tt.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ],
          // CATALOG-UX: the D1 description finally renders — the
          // DB carries the site's own Arabic copy; start-aligned
          // (long centered body text reads badly in RTL).
          if ((p.description ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                str.descriptionTitle,
                style: tt.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(p.description!, style: tt.bodyMedium),
            ),
          ],
        ],
      ),
    );
  }
}

/// SHOP-W4B2: one §8 price-tier box (handoff README:362-366 mirrored on the
/// ShopSurface tokens — never imported): 16 padding, round 16 px radio dot,
/// 14/600 label, mono price at the end with "EGP / unit" micro. Selected =
/// red border + surfaceRaised + red dot with white check. [.single] = the
/// one-price box for pricingShape single/retailOnly (its website sentence =
/// MISSING LABEL — price data only). The boxes carry NO description copy:
/// the retail one has no frozen getter (MISSING LABEL) and the cheaper
/// lines live under the page's price (finder-visibility — see _header).
class _IdentityTierBox extends StatelessWidget {
  final Product p;
  final bool wholesaleBox;
  final bool selected;
  final VoidCallback? onTap;

  const _IdentityTierBox({
    required this.p,
    this.wholesaleBox = false,
    this.selected = false,
    required this.onTap,
  });

  const _IdentityTierBox.single({required this.p})
    : wholesaleBox = false,
      selected = false,
      onTap = null;

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    final str = context.str;
    final label = wholesaleBox ? str.wholesale : str.retail;
    final price = wholesaleBox
        ? (p.wholesalePrice ?? p.retailPrice)
        : p.retailPrice;
    Widget priceWrap() => Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 6,
      children: [
        Text(
          formatMoney(price),
          style: TextStyle(
            fontFamily: ShopFonts.mono,
            fontSize: onTap == null ? 20 : 15,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: c.ink,
          ),
        ),
        Text(
          '${str.egp} / ${str.unitLabel(p.unit)}',
          style: TextStyle(
            fontFamily: bodyFamily,
            fontSize: 11,
            height: 1.5,
            color: c.inkMuted,
          ),
        ),
      ],
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? c.surfaceRaised : c.surface,
          border: Border.all(color: selected ? c.signal : c.line),
        ),
        child: onTap == null
            ? priceWrap()
            : Row(
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? c.signal : null,
                      border: selected
                          ? null
                          : Border.all(color: c.lineControl),
                    ),
                    child: selected
                        ? Icon(Icons.check, size: 11, color: c.signalInk)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: bodyFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  priceWrap(),
                ],
              ),
      ),
    );
  }
}
