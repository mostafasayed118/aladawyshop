import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// Glassmorphism card — matches adawygroup.com glass header aesthetic.
/// Light mode uses a SOLID surface (readable), dark keeps the blur glass.
/// v2: token radii, soft shadow, optional gradient-border highlight.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool highlight;

  /// Opt-in contrast scrim for text-over-image usage (R3 audit): a
  /// colorScheme-derived [ColorScheme.scrim] gradient behind [child] where
  /// the DARK glass overlaps imagery (the light card is already solid).
  final bool scrim;
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.highlight = false,
    this.scrim = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    Widget card;
    if (dark) {
      // 6.6: isolate the saveLayer — without this every scroll frame
      // repaints all blurred cards on the page.
      card = RepaintBoundary(
        child: ClipRRect(
          borderRadius: AppRadius.lgAll,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.72),
                borderRadius: AppRadius.lgAll,
                border: Border.all(
                  color: highlight
                      ? scheme.primary.withValues(alpha: 0.45)
                      : scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: scrim
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                scheme.scrim.withValues(alpha: 0.45),
                                scheme.scrim.withValues(alpha: 0.25),
                              ],
                            ),
                          ),
                        ),
                        child,
                      ],
                    )
                  : child,
            ),
          ),
        ),
      );
    } else {
      card = Container(
        padding: padding,
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: AppRadius.lgAll,
          border: Border.all(
            color: highlight
                ? scheme.secondary.withValues(alpha: 0.5)
                : theme.dividerColor,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: child,
      );
    }
    if (onTap == null) return card;
    return InkWell(borderRadius: AppRadius.lgAll, onTap: onTap, child: card);
  }
}
