import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/domain/print_models.dart';

/// Grid card for the catalog. The Card/InkWell/text block is the shared
/// [AdawyCatalogProductCard] (REUSE-W2 A6); this file owns the print media
/// block: mock phase, no product imagery yet (bundled assets are a future
/// task, shop_app D1 path)  a theme-owned icon block stands in.
class ProductCard extends StatelessWidget {
  final PrintProduct product;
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
      // more columns -> shorter cells, the icon block absorbs the squeeze.
      media: Container(
        color: scheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          Icons.print_outlined,
          size: 40,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
