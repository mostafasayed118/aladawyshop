import 'package:flutter/material.dart';

import '../../../../shared/domain/print_models.dart';

/// Grid card for the catalog. Mock phase: no product imagery yet (bundled
/// assets are a future task, shop_app D1 path) — a theme-owned icon block
/// stands in; text ellipsizes (AHEM wrap-starvation lesson).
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
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Flexible icon block: wider window classes fit more columns →
            // shorter cells — the block absorbs the squeeze so the text
            // never overflows.
            Flexible(
              child: Container(
                color: scheme.surfaceContainerHighest,
                alignment: Alignment.center,
                child: Icon(
                  Icons.print_outlined,
                  size: 40,
                  color: scheme.onSurfaceVariant,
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
