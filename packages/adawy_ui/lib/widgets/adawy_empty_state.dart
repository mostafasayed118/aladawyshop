import 'package:flutter/material.dart';

import '../src/haptics/adawy_haptics.dart';
import '../theme/app_tokens.dart';

/// Severity tone of an [AdawyEmptyState]  picks the illustration tint from
/// the ambient colorScheme (no hardcoded colors, HARD RULE 2).
enum AdawyEmptyStateTone {
  /// Plain empty content (default)  muted surface tint.
  neutral,

  /// Informational emptiness (e.g. first-run, nothing queued yet).
  info,

  /// Emptiness caused by failure (e.g. a load error left the view bare).
  error,
}

/// Shared empty-state pattern (TASK UI-KIT-R1): tinted illustration icon +
/// title + optional CTA, centered in a plain body. Strings stay
/// caller-owned (HARD RULE 1)  the canonical shared copy lives in
/// adawy_l10n: `str.commonEmptyTitle` / `str.commonEmptyCta`.
class AdawyEmptyState extends StatelessWidget {
  /// Localized title (e.g. `str.commonEmptyTitle`).
  final String title;

  /// Illustration icon  configurable per surface (inbox, search-off,
  /// sync-problem, ...).
  final IconData icon;

  /// Severity tone driving the icon tint.
  final AdawyEmptyStateTone tone;

  /// Optional failure detail rendered between the illustration and the
  /// title in `scheme.error` (e.g. the load error that left the surface
  /// empty). Null renders nothing.
  final String? errorText;

  /// Localized CTA label (e.g. `str.commonEmptyCta`). When null the state
  /// renders without the CTA.
  final String? actionLabel;

  /// CTA handler  pairs with [actionLabel].
  final VoidCallback? onAction;

  const AdawyEmptyState({
    super.key,
    required this.title,
    this.icon = Icons.inbox_outlined,
    this.tone = AdawyEmptyStateTone.neutral,
    this.errorText,
    this.actionLabel,
    this.onAction,
  });

  Color _tint(ColorScheme scheme) => switch (tone) {
    AdawyEmptyStateTone.neutral => scheme.onSurfaceVariant,
    AdawyEmptyStateTone.info => scheme.primary,
    AdawyEmptyStateTone.error => scheme.error,
  };

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final tint = _tint(scheme);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint.withValues(alpha: 0.12),
            ),
            child: Icon(icon, size: 40, color: tint),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (errorText != null) ...[
            Text(
              errorText!,
              textAlign: TextAlign.center,
              style: tt.bodySmall?.copyWith(color: scheme.error),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Text(
            title,
            style: tt.bodyLarge,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonal(
              onPressed: onAction == null
                  ? null
                  : () {
                      AdawyHaptics.light();
                      onAction!();
                    },
              // 48x48 minimum hit target (R3 touch-target audit).
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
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
