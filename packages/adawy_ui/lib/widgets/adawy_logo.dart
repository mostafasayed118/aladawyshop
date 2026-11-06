import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Premium Adawy mark  ink/bronze gradient tile + wordmark.
/// Used in AppBar, splash, login, onboarding for one brand voice.
///
/// TODO: migrate to SVG via AdawySvgIcon once a vector brand asset exists
/// (no .svg logo shipped in the repo today, so the drawn mark stays).
class AdawyLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  const AdawyLogo({super.key, this.size = 30, this.showWordmark = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: dark
                  ? [AppColors.bronzeLight, AppColors.bronze]
                  : [AppColors.ink, AppColors.inkWarm],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(size * 0.32),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Text(
              'A',
              style: TextStyle(
                // Brand tile is fixed ink-gradient; white is the only
                // sanctioned non-theme color here (light mode tile is dark
                // ink, so onInk white is the counterpart — not a surface
                // or text-role bypass).
                color: dark ? AppColors.ink : Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: size * 0.55,
                height: 1,
              ),
            ),
          ),
        ),
        if (showWordmark) ...[
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ADAWY GROUP',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(letterSpacing: 1.6),
              ),
              Text(
                'Move As One',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
