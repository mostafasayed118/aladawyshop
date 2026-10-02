import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// Tappable product card (grid cell). Tap → detail via `push` (wired by the
/// page). Cart actions are T9 — this card shows info + tier price only.
class ProductCard extends StatelessWidget {
  final Product product;
  final PriceStrategy strategy;
  final VoidCallback onTap;
  final VoidCallback? onAdd;
  const ProductCard({
    super.key,
    required this.product,
    required this.strategy,
    required this.onTap,
    this.onAdd,
  });

  static List<Color> tintFor(String category, ColorScheme scheme) {
    return switch (category) {
      'مستلزمات المائدة' => [scheme.primary, scheme.tertiary],
      'أكياس وتغليف' => [scheme.secondary, scheme.primary],
      'فويل وورق' => [scheme.tertiary, scheme.secondary],
      'لواصق' => [scheme.primary, scheme.secondary],
      'أدوات المطبخ' => [scheme.secondary, scheme.tertiary],
      _ => [scheme.tertiary, scheme.primary],
    };
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final accent = Theme.of(context).brightness == Brightness.dark
        ? scheme.primary
        : scheme.secondary;
    final tint = tintFor(product.category, scheme);
    final p = product;
    return GlassCard(
      highlight: p.bestSeller,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Real shelf imagery (D1) — photo block on top (site-style square
            // when the cell is tall enough), badges overlaid so nothing
            // covers them. FLEXIBLE, not fixed: wider window classes fit
            // more columns → shorter cells — the photo absorbs the squeeze
            // so texts never overflow (flutter_test AHEM fonts are the worst
            // case). cacheWidth: the bundled webp is 600px; a card cell
            // never needs more than ~300 decoded px.
            Flexible(
              child: Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: AdawyProductImage(
                        imageUrl: p.imagePath,
                        fit: BoxFit.cover,
                        cacheWidth: 300,
                        errorWidget: (_, _, _) => Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: tint,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(
                            Icons.inventory_2_rounded,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (p.bestSeller || p.isNew || p.isWholesaleItem)
                    Positioned(
                      top: AppSpacing.xs,
                      left: AppSpacing.xs,
                      child: Row(
                        children: [
                          if (p.bestSeller)
                            _badge(context, str.bestSeller, accent),
                          if (p.bestSeller && p.isNew)
                            const SizedBox(width: AppSpacing.xs),
                          if (p.isNew) _badge(context, str.newItem, accent),
                        ],
                      ),
                    ),
                  // Wholesale badge rides bottom-right so the best-seller/new
                  // pills never collide with it on a small grid cell.
                  if (p.isWholesaleItem)
                    Positioned(
                      bottom: AppSpacing.xs,
                      right: AppSpacing.xs,
                      child: _badge(context, str.wholesaleItem, accent),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              str.productName(p.nameAr, p.nameEn),
              style: tt.titleSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '#${p.code} • ${str.unitLabel(p.unit)}',
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${strategy.price(p).toStringAsFixed(0)} ${str.egp} / ${str.unitLabel(p.unit)}',
                    style: tt.titleSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (p.isWholesaleItem)
                  Icon(Icons.trending_down_rounded, size: 13, color: accent),
                if (onAdd != null)
                  IconButton(
                    tooltip: str.addToQuote,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.add_circle_rounded, color: accent),
                    onPressed: onAdd,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Site-style pill badge overlaid on the image — solid scheme surface so it
  /// stays readable over any photo (hard rule: no hardcoded colors).
  Widget _badge(BuildContext context, String label, Color accent) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: accent.withValues(alpha: 0.40)),
      ),
      child: Text(
        label,
        style: tt.labelSmall?.copyWith(
          color: accent,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
