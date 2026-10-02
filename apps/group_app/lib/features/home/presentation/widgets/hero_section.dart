import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../shared/content/group_content_models.dart';

/// Home hero band — brand + the group tagline from the bundled content.
/// Mobile: full-bleed stacked band (like pack_app's home hero).
/// Tablet/desktop: same band, content capped at 1440.
/// One-shot entrance: TweenAnimationBuilder fade + 12px rise, 500ms —
/// retargets to the same end on rebuilds so locale flips don't replay.
class GroupHeroSection extends StatelessWidget {
  final CompanyInfo group;
  final VoidCallback onContact;

  const GroupHeroSection({
    super.key,
    required this.group,
    required this.onContact,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).languageCode;
    return Container(
      color: scheme.primary,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: 1),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - v)),
            child: child,
          ),
        ),
        child: AdawyContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                str.groupHeroEyebrow.toUpperCase(),
                style: tt.labelMedium?.copyWith(
                  color: scheme.onPrimary.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                group.name.byLocale(locale),
                style: tt.displayLarge?.copyWith(color: scheme.onPrimary),
              ),
              const SizedBox(height: 12),
              Text(
                group.tagline.byLocale(locale),
                style: tt.bodyLarge?.copyWith(
                  color: scheme.onPrimary.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => context.go('/companies'),
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.onPrimary,
                        foregroundColor: scheme.primary,
                      ),
                      child: Text(str.groupCtaExplore),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onContact,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onPrimary,
                      ),
                      child: Text(str.groupCtaContact),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
