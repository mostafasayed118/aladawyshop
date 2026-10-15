import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/catalog_models.dart';

/// One catalog card in the strips/grids, now the shared
/// [AdawyCatalogProductCard] shell (SWEEP-1 T-C): the shell owns the
/// Card + InkWell + Flexible-media + text block; this wrapper owns the
/// group specifics — bundled image with the decode budget, the company
/// label as the description line, and the unified /product/:companyId/:slug
/// push. [companyLabel] is resolved by the caller from GroupContent
/// (names are content, not l10n).
class ProductCard extends StatelessWidget {
  final CatalogHit product;
  final String companyLabel;
  final double width;

  const ProductCard({
    super.key,
    required this.product,
    required this.companyLabel,
    this.width = 150,
  });

  /// Decode budget: display width × DPR, clamped to the bundled masters'
  /// native 600px. Degenerate DPR caps at the source resolution.
  int _cacheWidth(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (!width.isFinite || !dpr.isFinite || dpr <= 0) return 600;
    return (width * dpr).round().clamp(1, 600);
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: AdawyCatalogProductCard(
        onTap: () =>
            context.push('/product/${product.companyId}/${product.slug}'),
        title: product.name.byLocale(locale),
        description: companyLabel,
        media: Image.asset(
          product.image,
          width: double.infinity,
          fit: BoxFit.cover,
          // Decode at display size (card width × DPR)  the bundled
          // 600×600 webp masters decode full-size otherwise.
          cacheWidth: _cacheWidth(context),
          errorBuilder: (_, _, _) => Container(
            color: scheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(
              Icons.inventory_2_outlined,
              size: 32,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
