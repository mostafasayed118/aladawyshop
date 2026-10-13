import 'package:flutter/material.dart';

/// Shared catalog product card shell (REUSE-W2 A6): the Card + InkWell +
/// Flexible-media + 12px-padding + title/titleSmall + desc/bodySmall block
/// both the pack and print catalog grids render. The caller owns the media
/// block (pack: AspectRatio+Hero+AdawyProductImage, print: theme icon
/// container), the localized title/description strings and the onTap —
/// the shell owns everything else so the two cards stay tree-identical.
/// The [media] sits inside a `Flexible` so the image/icon block absorbs
/// the squeeze of shorter grid cells (responsive standard) and the text
/// block never overflows.
class AdawyCatalogProductCard extends StatelessWidget {
  /// The media block rendered inside the card's `Flexible` head.
  final Widget media;

  /// Localized product name (titleSmall, 1 line, ellipsis).
  final String title;

  /// Localized product description (bodySmall on onSurfaceVariant,
  /// 2 lines, ellipsis).
  final String description;

  final VoidCallback onTap;

  const AdawyCatalogProductCard({
    super.key,
    required this.media,
    required this.title,
    required this.description,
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
            Flexible(child: media),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: tt.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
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
