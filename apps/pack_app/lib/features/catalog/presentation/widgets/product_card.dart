import 'package:adawy_ui/adawy_ui.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';
import 'package:flutter/material.dart';

import '../../../../shared/domain/pack_models.dart';

/// Grid card for the catalog. The Card/InkWell/text block is the shared
/// [AdawyCatalogProductCard] (REUSE-W2 A6); this file owns the pack media
/// block: image loads from aladawypack.com with an icon placeholder
/// fallback (offline-safe); bundling is a future task (same path shop_app
/// took with D1).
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
    final scheme = Theme.of(context).colorScheme;
    return AdawyCatalogProductCard(
      onTap: onTap,
      title: product.name(locale),
      description: product.desc(locale),
      // The shell wraps the media in a Flexible: wider window classes fit
      // more columns -> shorter cells, the image absorbs the squeeze.
      media: AspectRatio(
        aspectRatio: 1.4,
        // R3 a11y/motion: catalog -> detail hero flight, tag mirrors
        // the detail page's image ('pack-product-<slug>').
        child: Hero(
          tag: 'pack-product-${product.slug}',
          child: AdawyProductImage(
            imageUrl: product.imageUrl,
            assetPrefixes: PackAssetPrefixes.table,
            fit: BoxFit.cover,
            cacheWidth: 400,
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
    );
  }
}
