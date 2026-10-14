import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/data/pack_asset_prefixes.dart';
import '../../../../shared/domain/pack_models.dart';

/// Hero band. Mobile: full-bleed stacked hero, by-the-numbers below on the
/// page surface. Tablet/desktop: ONE primary band with the hero text and the
/// numbers grid side by side (approved Home spec); content capped at the
/// wide breakpoint.
class HeroSection extends StatelessWidget {
  const HeroSection({super.key});

  @override
  Widget build(BuildContext context) {
    return ResponsiveLayoutBuilder(
      builder: (context, size) {
        if (size == WindowSize.mobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Hero(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: NumbersGrid(numbers: siteNumbers),
              ),
            ],
          );
        }
        final scheme = Theme.of(context).colorScheme;
        return Container(
          color: scheme.primary,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          child: AdawyContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(flex: 3, child: HeroContent()),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 2,
                      child: NumbersGrid(
                        numbers: siteNumbers,
                        aspectRatio: 1.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const PlantCollage(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class Hero extends StatelessWidget {
  const Hero({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.primary,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
      child: const AdawyContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HeroContent(),
            SizedBox(height: 20),
            PlantCollage(height: 120),
          ],
        ),
      ),
    );
  }
}

/// The plant band  four factory photos mirroring the site hero collage
/// (rotogravure rolls, film inspection, press operator, quality control).
/// Asset-first via [AdawyProductImage] + [PackAssetPrefixes]: bundled webp
/// offline, network fallback for unmapped URLs, icon last resort. No text →
/// no l10n; direction-neutral (the Row flips order in RTL, photos don't care).
class PlantCollage extends StatelessWidget {
  final double height;

  const PlantCollage({super.key, this.height = 160});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('heroPlantCollage'),
      height: height,
      child: Row(
        children: [
          for (final url in factoryPhotos)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AdawyProductImage(
                    imageUrl: url,
                    assetPrefixes: PackAssetPrefixes.table,
                    cacheWidth: 500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The animated hero copy + CTAs  shared by the stacked (mobile) and
/// side-by-side (tablet/desktop) hero layouts.
class HeroContent extends StatelessWidget {
  const HeroContent({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // One-shot entrance: fade + 12px rise. TweenAnimationBuilder (no dep),
    // retargets to the same end on rebuilds so locale flips don't replay.
    return TweenAnimationBuilder<double>(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            str.packHeroEyebrow.toUpperCase(),
            style: tt.labelMedium?.copyWith(
              color: scheme.onPrimary.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            str.packHeroTitle,
            style: tt.displayLarge?.copyWith(color: scheme.onPrimary),
          ),
          const SizedBox(height: 12),
          Text(
            str.packHeroSub,
            style: tt.bodyLarge?.copyWith(
              color: scheme.onPrimary.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => context.go('/builder'),
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.onPrimary,
                    foregroundColor: scheme.primary,
                  ),
                  child: Text(str.packCtaQuote),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.go('/about'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.onPrimary,
                  ),
                  child: Text(str.packCtaCapabilities),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// By-the-numbers grid  the shared adawy_ui `AdawyCountUpGrid` (W4 S-2
/// extraction of the former app-local stateful copy) fed this app's four
/// site stats. Fixed 2-column shell (the narrow side-by-side hero pane
/// passes a taller cell via [aspectRatio]; 1.85 is the tuned mobile value).
class NumbersGrid extends StatelessWidget {
  final SiteNumbers numbers;

  /// Cell aspect (w/h). Test-font AHEM glyphs exaggerate overflow, but the
  /// layout must still survive them  AGENTS lesson.
  final double aspectRatio;
  const NumbersGrid({
    super.key,
    required this.numbers,
    this.aspectRatio = 1.85,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final n = numbers;
    return AdawyCountUpGrid(
      stats: [
        AdawyCountUpStat(target: n.foundedYear, label: str.packFounded),
        AdawyCountUpStat(
          target: n.capacityTonsPerYear,
          grouped: true,
          suffix: ' t/yr',
          label: str.packCapacity,
        ),
        AdawyCountUpStat(
          target: n.printColors,
          suffix: '+',
          label: str.packPrintColors,
        ),
        AdawyCountUpStat(
          target: n.maxWebWidthMm,
          grouped: true,
          suffix: ' mm',
          label: str.packWebWidth,
        ),
      ],
      delegateBuilder: (constraints) =>
          SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: aspectRatio,
          ),
    );
  }
}
