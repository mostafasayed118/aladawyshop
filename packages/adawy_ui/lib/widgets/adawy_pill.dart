import 'package:flutter/material.dart';

/// The shared pill chip (W3 U-1): the radius-99 / alpha-.12 / labelMedium
/// recipe used by category/badge chips across the apps. `bordered` renders
/// the shop product-card overlay variant — solid scheme surface + accent
/// border so it stays readable over any photo (no hardcoded colors).
///
/// CARD-UX: passing [onColor] selects the SOLID variant — bg [color], text
/// [onColor] — for the strongest badge weight over photos (e.g. best-seller
/// vs new). Both colors are scheme tokens handed in by the caller.
class AdawyPill extends StatelessWidget {
  final String label;
  final Color color;
  final bool bordered;

  /// Non-null → solid fill (bg [color], text [onColor]); overrides `bordered`.
  final Color? onColor;

  const AdawyPill({
    super.key,
    required this.label,
    required this.color,
    this.bordered = false,
    this.onColor,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final solid = onColor;
    if (solid != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: tt.labelSmall?.copyWith(
            color: solid,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    if (bordered) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: 0.40)),
        ),
        child: Text(
          label,
          style: tt.labelSmall?.copyWith(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: tt.labelMedium?.copyWith(color: color),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
