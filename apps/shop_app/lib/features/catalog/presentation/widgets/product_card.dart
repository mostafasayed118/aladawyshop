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
  const ProductCard(
      {super.key, required this.product, required this.strategy, required this.onTap, this.onAdd});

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
    final accent = Theme.of(context).brightness == Brightness.dark ? scheme.primary : scheme.secondary;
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
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: tint, begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    p.imagePath,
                    fit: BoxFit.cover,
                    // Bundled real shelf imagery (D1); gradient icon stays
                    // as the offline fallback if a path is ever missing.
                    errorBuilder: (_, _, _) => const Icon(
                        Icons.inventory_2_rounded,
                        color: Colors.white,
                        size: 22),
                  ),
                ),
                const Spacer(),
                if (p.bestSeller)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: accent.withValues(alpha: 0.40)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.local_fire_department_rounded, size: 11, color: accent),
                        const SizedBox(width: 3),
                        Text(str.bestSeller,
                            style: tt.labelSmall?.copyWith(
                                color: accent, fontSize: 10, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(str.productName(p.nameAr, p.nameEn),
                style: tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            Text('#${p.code} • ${str.unitLabel(p.unit)}',
                style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                      '${strategy.price(p).toStringAsFixed(0)} ${str.egp} / ${str.unitLabel(p.unit)}',
                      style: tt.titleSmall?.copyWith(color: accent, fontWeight: FontWeight.w900)),
                ),
                if (p.wholesalePrice != null && p.wholesalePrice! < p.retailPrice)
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
}
