import 'package:flutter/material.dart';

import '../src/haptics/adawy_haptics.dart';
import '../theme/app_tokens.dart';

/// The shared not-found pattern (TASK 34-S8 shape, extracted for pack+group):
/// search icon + localized message + optional '#code' + optional way-home
/// CTA, centered in a plain body. Strings stay caller-owned (HARD RULE 1) —
/// this widget renders only.
class AdawyNotFoundView extends StatelessWidget {
  /// Localized not-found text (e.g. `str.packNoResults`).
  final String message;

  /// Optional offending identifier shown small under the message.
  final String? code;

  /// Optional localized CTA label (e.g. `str.packNavHome`).
  final String? actionLabel;

  /// Optional CTA handler — typically `context.go('/home')`.
  final VoidCallback? onAction;

  const AdawyNotFoundView({
    super.key,
    required this.message,
    this.code,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 56,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            style: tt.bodyLarge,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          if (code != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              code!,
              style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.tonal(
              onPressed: onAction == null
                  ? null
                  : () {
                      AdawyHaptics.light();
                      onAction!();
                    },
              // 48x48 minimum hit target (R3 touch-target audit).
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
              ),
              child: Text(
                actionLabel!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
