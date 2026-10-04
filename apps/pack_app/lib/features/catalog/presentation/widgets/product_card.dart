import 'package:adawy_ui/adawy_ui.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';
import 'package:flutter/material.dart';

import '../../../../shared/domain/pack_models.dart';

/// Grid card for the catalog. Image loads from aladawypack.com with an
/// icon placeholder fallback (offline-safe); bundling is a future task
/// (same path shop_app took with D1).
class ProductCard extends StatelessWidget {
  final PackProduct product;
  final String locale;
  final VoidCallback onTap;
  const ProductCard({
    super.key,
    required this.product,
    required this.locale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Flexible photo: wider window classes fit more columns →
            // shorter cells — the image absorbs the squeeze so the text
            // block never overflows.
            Flexible(
              child: AspectRatio(
                aspectRatio: 1.4,
                // R3 a11y/motion: catalog -> detail hero flight, tag mirrors
                // the detail page's image ('pack-product-<slug>').
                child: Hero(
                  tag: 'pack-product-${product.slug}',
                  child: AdawyProductImage(
                    imageUrl: product.imageUrl,
                    assetPrefixes: PackAssetPrefixes.table,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Container(
                      color: scheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.inventory_2_outlined,
                        size: 40,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    placeholder: (_, _) =>
                        Container(color: scheme.surfaceContainerHighest),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name(locale),
                    style: tt.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.desc(locale),
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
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
