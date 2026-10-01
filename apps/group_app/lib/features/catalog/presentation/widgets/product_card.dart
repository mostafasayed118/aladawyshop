import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/catalog_models.dart';

/// One catalog card in the strips/grids — bundled image, name, company
/// chip. Taps push the unified product route /product/:companyId/:slug.
/// [companyLabel] is resolved by the caller from GroupContent (names are
/// content, not l10n).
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

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: GlassCard(
        padding: EdgeInsets.zero,
        onTap: () =>
            context.push('/product/${product.companyId}/${product.slug}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Imagery must be Flexible — grid cells squeeze on shorter
            // viewports, never overflow (RESPONSIVE_STANDARD gate rule).
            Flexible(
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg)),
                child: Image.asset(
                  product.image,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: scheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: Icon(Icons.inventory_2_outlined,
                        size: 32, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name.byLocale(locale),
                    style: tt.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    companyLabel,
                    style: tt.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
