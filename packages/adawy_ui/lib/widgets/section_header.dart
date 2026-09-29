import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Section header with staggered fade/slide animation.
/// Uses textTheme — one typographic voice across tabs.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final int count;
  const SectionHeader({super.key, required this.title, this.action, this.onAction, this.count = 0});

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
        Flexible(
          child: Text(title, style: tt.titleMedium, overflow: TextOverflow.ellipsis),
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
            child: Text('$count',
                style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
          ),
        ],
        const Spacer(),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: scheme.secondary,
              textStyle: tt.labelMedium,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(action!, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 2),
                const Icon(Icons.arrow_forward_rounded, size: 14),
              ],
            ),
          ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideX(begin: 0.08, end: 0);
  }
}
