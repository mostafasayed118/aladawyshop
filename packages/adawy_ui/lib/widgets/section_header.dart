import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../src/haptics/adawy_haptics.dart';

/// Section header with staggered fade/slide animation.
/// Uses textTheme — one typographic voice across tabs.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final int count;
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [scheme.secondary, scheme.tertiary],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        const SizedBox(width: 8),
        // Expanded (not Flexible+Spacer): the title ellipsizes and the action
        // always fits — long EN titles on narrow phones must never overflow.
        Expanded(
          child: Text(
            title,
            style: tt.titleMedium,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              '$count',
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
        if (action != null) ...[
          const SizedBox(width: 8),
          // Flexible so even fallback font metrics (tests render Ahem blocks
          // — no bundled Cairo) can never blow the row; on device with real
          // Cairo the button takes its natural intrinsic width.
          Flexible(
            child: TextButton(
              onPressed: onAction == null
                  ? null
                  : () {
                      AdawyHaptics.selection();
                      onAction!();
                    },
              style: TextButton.styleFrom(
                foregroundColor: scheme.secondary,
                textStyle: tt.labelMedium,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                // 48 logical px minimum hit height (R3 touch-target audit):
                // width stays intrinsic via shrinkWrap — the 48 is vertical.
                minimumSize: const Size(0, 48),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(action!, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 2),
                  // See-all arrow mirrors in RTL (Material spec): flip the
                  // glyph visually — IconData unchanged.
                  Transform.flip(
                    flipX: Directionality.of(context) == TextDirection.rtl,
                    child: const Icon(Icons.arrow_forward_rounded, size: 14),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ).animate().fadeIn(duration: 400.ms).slideX(begin: 0.08, end: 0);
  }
}
