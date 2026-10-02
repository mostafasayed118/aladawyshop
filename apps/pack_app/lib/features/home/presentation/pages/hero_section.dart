import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

String thousands(int v) {
  final s = v.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    buf.write(s[i]);
    final remaining = s.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) buf.write(',');
  }
  return buf.toString();
}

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
            child: Row(
              children: [
                Expanded(flex: 3, child: const HeroContent()),
                const SizedBox(width: 24),
                Expanded(
                  flex: 2,
                  child: NumbersGrid(numbers: siteNumbers, aspectRatio: 1.4),
                ),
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
      child: const AdawyContentWidth(child: HeroContent()),
    );
  }
}

/// The animated hero copy + CTAs — shared by the stacked (mobile) and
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

/// By-the-numbers grid. The four stats count up once on first paint,
/// staggered left-to-right via interval curves (a single shared clock —
/// no per-stat timers, so tests stay deterministic). Honors
/// MediaQuery.disableAnimations (reduced motion = static values).
class NumbersGrid extends StatefulWidget {
  final SiteNumbers numbers;

  /// Cell aspect (w/h). 1.85 is the tuned mobile value; the narrow
  /// side-by-side hero pane passes a taller cell so the count-up number +
  /// label keep headroom (test-font AHEM glyphs exaggerate, but the layout
  /// must survive them — AGENTS lesson).
  final double aspectRatio;
  const NumbersGrid({
    super.key,
    required this.numbers,
    this.aspectRatio = 1.85,
  });

  @override
  State<NumbersGrid> createState() => _NumbersGridState();
}

class _NumbersGridState extends State<NumbersGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Reduced motion (and the test binding) pins the clock to the final
      // state — never leave it at zero.
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _clock.value = 1;
      } else {
        _clock.forward();
      }
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final n = widget.numbers;
    final stats = [
      (target: n.foundedYear, suffix: '', group: false, label: str.packFounded),
      (
        target: n.capacityTonsPerYear,
        suffix: ' t/yr',
        group: true,
        label: str.packCapacity,
      ),
      (
        target: n.printColors,
        suffix: '+',
        group: false,
        label: str.packPrintColors,
      ),
      (
        target: n.maxWebWidthMm,
        suffix: ' mm',
        group: true,
        label: str.packWebWidth,
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: widget.aspectRatio,
      children: [
        for (final (i, stat) in stats.indexed)
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) {
                    final curve = Interval(
                      0.12 * i,
                      1,
                      curve: Curves.easeOutCubic,
                    );
                    final value = (stat.target * curve.transform(_clock.value))
                        .round();
                    final text = stat.group
                        ? '${thousands(value)}${stat.suffix}'
                        : '$value${stat.suffix}';
                    return Text(
                      text,
                      style: tt.titleLarge?.copyWith(color: scheme.secondary),
                      textDirection: TextDirection.ltr,
                    );
                  },
                ),
                Text(
                  stat.label,
                  style: tt.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
