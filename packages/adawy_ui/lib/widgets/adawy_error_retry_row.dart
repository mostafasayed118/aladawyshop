import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../src/haptics/adawy_haptics.dart';
import '../theme/app_tokens.dart';

/// Shared code-aware retry affordance (TASK UI-KIT-R1): error icon + short
/// message + retry button in one compact row, for inline failure surfaces
/// (sync banners, load errors, auth snackbar replacements).
///
/// Strings stay caller-owned (HARD RULE 1) — this widget renders only. The
/// canonical shared copy lives in adawy_l10n: `str.commonErrorTitle`,
/// `str.commonRetry`, `str.commonDiagnosticCode`.
///
/// The optional [diagnosticCode] is a stable failure code (e.g. an
/// `AuthErrorCode.name` or a sync verdict token), NOT free text. It renders
/// in DEBUG BUILDS ONLY so field reports can carry it without exposing
/// internal codes in release UI.
class AdawyErrorRetryRow extends StatelessWidget {
  /// Test seam: [kDebugMode] is a compile-time const that cannot be flipped
  /// at runtime, so release behavior is simulated by overriding this static.
  @visibleForTesting
  static bool showDiagnosticCodes = kDebugMode;

  /// Short localized failure message (1-2 lines).
  final String message;

  /// Localized retry label (e.g. `str.commonRetry`). When null the row
  /// renders without the button.
  final String? actionLabel;

  /// Retry handler — pairs with [actionLabel].
  final VoidCallback? onRetry;

  /// Stable failure code shown debug-only next to the message.
  final String? diagnosticCode;

  const AdawyErrorRetryRow({
    super.key,
    required this.message,
    this.actionLabel,
    this.onRetry,
    this.diagnosticCode,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.error_outline_rounded, color: scheme.error),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                style: tt.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (diagnosticCode != null && showDiagnosticCodes) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '[$diagnosticCode]',
                  style: tt.labelSmall?.copyWith(color: scheme.outline),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (actionLabel != null)
          // Unflexed but CLAMPED: a flexed slot would steal half the free
          // space from the message's Expanded (both flex:1 — proven by the
          // golden). The maxWidth clamp + single-line ellipsis is what keeps
          // the row overflow-safe at large textScale: the label truncates
          // instead of blowing the row on narrow surfaces.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: FilledButton.tonal(
              onPressed: onRetry == null
                  ? null
                  : () {
                      AdawyHaptics.light();
                      onRetry!();
                    },
              // 48x48 minimum hit target (R3 touch-target audit; M3 default
              // is 64x40 — the height fell 8px short of the 48 floor).
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
              ),
              child: Text(
                actionLabel!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }
}
