import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// SHOP-CLIENT micro-fix: the old tint ladder was a hardcoded AR switch —
/// the same AR category keys (DB values, mirrored by str.categoryLabel) now
/// live in one const map of scheme-role pairs with a default fallback.
enum _TintRole { primary, secondary, tertiary }

const Map<String, (_TintRole, _TintRole)> _tintByCategory = {
  'مستلزمات المائدة': (_TintRole.primary, _TintRole.tertiary),
  'أكياس وتغليف': (_TintRole.secondary, _TintRole.primary),
  'فويل وورق': (_TintRole.tertiary, _TintRole.secondary),
  'لواصق': (_TintRole.primary, _TintRole.secondary),
  'أدوات المطبخ': (_TintRole.secondary, _TintRole.tertiary),
};

Color _roleColor(_TintRole role, ColorScheme scheme) => switch (role) {
  _TintRole.primary => scheme.primary,
  _TintRole.secondary => scheme.secondary,
  _TintRole.tertiary => scheme.tertiary,
};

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
    final (a, b) =
        _tintByCategory[category] ?? (_TintRole.tertiary, _TintRole.primary);
    return [_roleColor(a, scheme), _roleColor(b, scheme)];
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
                          child: Icon(
                            Icons.inventory_2_rounded,
                            // SHOP-CLIENT micro-fix: token, not Colors.white
                            // (hard rule 2) — the gradient is scheme roles.
                            color: scheme.onPrimary,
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
                            AdawyPill(
                              label: str.bestSeller,
                              color: accent,
                              bordered: true,
                            ),
                          if (p.bestSeller && p.isNew)
                            const SizedBox(width: AppSpacing.xs),
                          if (p.isNew)
                            AdawyPill(
                              label: str.newItem,
                              color: accent,
                              bordered: true,
                            ),
                        ],
                      ),
                    ),
                  // Wholesale badge rides bottom-right so the best-seller/new
                  // pills never collide with it on a small grid cell.
                  if (p.isWholesaleItem)
                    Positioned(
                      bottom: AppSpacing.xs,
                      right: AppSpacing.xs,
                      child: AdawyPill(
                        label: str.wholesaleItem,
                        color: accent,
                        bordered: true,
                      ),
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
                    '${formatEgp(strategy.price(p))} ${str.egp} / ${str.unitLabel(p.unit)}',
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
}
