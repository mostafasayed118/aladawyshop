import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/domain/pricing.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';

/// Product detail — reached by `push` from the catalog card, so Back returns
/// to the grid (HARD RULES). Loads its row by store [code]; both tiers shown.
///
/// SHOP-SLIM-2: decomposed into private widgets (skeleton / not-found / loaded
/// body / header card / price card / related shelf / bottom bar / price row).
/// State ownership stays here: [_qty] lives in the State, children receive
/// values + callbacks. Visual tree byte-identical.
class ProductDetailPage extends StatefulWidget {
  final String code;
  const ProductDetailPage({super.key, required this.code});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  // CQ-03: future hoisted out of build — rebuilding (theme toggle, cart
  // badge, locale) must not re-fire the query.
  // TASK 34-P5: the row resolves through the shell-scoped CatalogCubit —
  // the page no longer reaches into the service locator directly.
  late final _product = context.read<CatalogCubit>().byCode(widget.code);

  // CATALOG-UX round 2: the same-category row resolves once, same pattern.
  late final _related = context.read<CatalogCubit>().related(widget.code);

  /// CATALOG-UX round 2: chosen quantity — null until the user touches the
  /// stepper, so a fresh page always opens at the item's B2B floor.
  int? _qty;

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return FutureBuilder(
      future: _product,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          // CATALOG-UX round 4: a skeleton mirroring the real layout (photo
          // block + title + price card) instead of a bare spinner — same
          // recipe as the catalog grid skeleton.
          return _DetailSkeleton(title: str.shopTitle);
        }
        final p = snap.data;
        if (p == null) {
          // TASK 34-S16: unknown store code — see [_DetailNotFound].
          return _DetailNotFound(title: str.shopTitle, code: widget.code);
        }
        final scheme = Theme.of(context).colorScheme;
        final accent = Theme.of(context).brightness == Brightness.dark
            ? scheme.primary
            : scheme.secondary;
        final qty = _qty ?? p.minQty;
        return _DetailLoaded(
          p: p,
          accent: accent,
          cheaper: p.isWholesaleItem,
          qty: qty,
          related: _related,
          canDecrement: qty > p.minQty,
          onDecrement: () => setState(() {
            final dec = qty - p.qtyMultiple;
            _qty = dec < p.minQty ? p.minQty : dec;
          }),
          onIncrement: () => setState(() => _qty = qty + p.qtyMultiple),
          onAddToCart: () {
            // R3: eyes-free confirmation the item landed.
            AdawyHaptics.success();
            context.read<CartCubit>().addQty(p, qty);
            context.push('/home/quote');
          },
          onOpenViewer: () => _openViewer(context, p),
          onShare: () => _shareProduct(context, p),
        );
      },
    );
  }

  /// CATALOG-UX round 2: OS share sheet with the item as text. The catch is
  /// deliberate — no share target (desktop tests, plugin-less env) keeps the
  /// button a silent no-op instead of crashing the page.
  Future<void> _shareProduct(BuildContext context, Product p) async {
    final str = context.str;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: str.productShareText(
            str.productName(p.nameAr, p.nameEn),
            '#${p.code}',
            '${formatEgp(p.retailPrice)} ${str.egp}',
          ),
        ),
      );
    } catch (_) {
      // no share target available — fail silently
    }
  }

  /// CATALOG-UX round 6: fullscreen photo viewer — contain-fit on the
  /// scheme surface (hard rule 2), free pinch+pan up to 5x, X to leave.
  /// Pinch on a 300px square is fiddly; the real inspection happens here.
  void _openViewer(BuildContext context, Product p) {
    showDialog<void>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final str = context.str;
        return Dialog.fullscreen(
          backgroundColor: scheme.surface,
          child: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: InteractiveViewer(
                    panEnabled: true,
                    maxScale: 5,
                    child: AdawyProductImage(
                      imageUrl: p.imagePath,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: AppSpacing.sm,
                  end: AppSpacing.sm,
                  child: IconButton.filledTonal(
                    tooltip: str.productZoomClose,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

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
              child: Container(height: 18, color: Theme.of(context).colorScheme.surfaceContainerHighest),
            ),
            const SizedBox(height: AppSpacing.sm),
            FractionallySizedBox(
              widthFactor: 0.4,
              child: Container(height: 12, color: Theme.of(context).colorScheme.surfaceContainerHighest),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(height: 120, color: Theme.of(context).colorScheme.surfaceContainerHighest),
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
              style: tt.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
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
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          _DetailHeaderCard(p: p, accent: accent, onOpenViewer: onOpenViewer)
              .animate().fadeIn().slideY(begin: 0.06, end: 0),
          const SizedBox(height: AppSpacing.md),
          _DetailPriceCard(p: p, accent: accent, cheaper: cheaper),
          const SizedBox(height: AppSpacing.md),
          // CATALOG-UX round 2: same-category shelf — one hop deeper
          // without a new search; hidden when the item is alone in its
          // category (or the deep-link repo hit failed).
          _RelatedShelf(related: related, accent: accent),
        ],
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
                ).animate().scale(
                  duration: 450.ms,
                  curve: Curves.easeOutBack,
                ),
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
            style: tt.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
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
              style: tt.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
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
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.titleSmall,
          ),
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
                  final rTint = ProductCard.tintFor(
                    r.categoryCode,
                    scheme,
                  );
                  return SizedBox(
                    width: 150,
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: InkWell(
                        onTap: () =>
                            context.push('/home/product/${r.code}'),
                        borderRadius: BorderRadius.circular(
                          AppRadius.md,
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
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
                                  errorWidget: (_, _, _) =>
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: rTint,
                                            begin: Alignment.topLeft,
                                            end:
                                                Alignment.bottomRight,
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
