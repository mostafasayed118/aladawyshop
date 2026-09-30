import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// Home tab — mirrors aladawypack.com/: hero, by-the-numbers, the four-step
/// line, the partner marquee, a catalogue preview and the closing CTA.
class PackHomePage extends StatelessWidget {
  const PackHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.packAppName),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _HeroSection(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionHeader(title: str.packProcessSection, count: processSteps.length),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(str.packProcessSub, style: Theme.of(context).textTheme.bodyMedium),
            ),
            _ProcessGrid(steps: processSteps, locale: locale),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionHeader(title: str.packPartnersSection),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: _PartnersMarquee(partners: partners),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(str.packPartnersSub,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionHeader(
                title: str.packProductsSection,
                count: products.length,
                action: str.packViewCatalog,
                onAction: () => context.go('/catalog'),
              ),
            ),
            SizedBox(
              height: 260,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                scrollDirection: Axis.horizontal,
                itemCount: 7,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _ProductPreviewCard(
                  product: products[i],
                  locale: locale,
                  onTap: () => context.go('/catalog'),
                ),
              ),
            ),
            _ClosingCta(background: scheme.primary, onPrimary: scheme.onPrimary),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(str.packFooterTagline,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

String _thousands(int v) {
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
class _HeroSection extends StatelessWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context) {
    return ResponsiveLayoutBuilder(
      builder: (context, size) {
        if (size == WindowSize.mobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Hero(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: _NumbersGrid(numbers: siteNumbers),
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
                Expanded(flex: 3, child: const _HeroContent()),
                const SizedBox(width: 24),
                Expanded(
                    flex: 2,
                    child: _NumbersGrid(numbers: siteNumbers, aspectRatio: 1.4)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.primary,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
      child: const AdawyContentWidth(child: _HeroContent()),
    );
  }
}

/// The animated hero copy + CTAs — shared by the stacked (mobile) and
/// side-by-side (tablet/desktop) hero layouts.
class _HeroContent extends StatelessWidget {
  const _HeroContent();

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
        child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(str.packHeroEyebrow.toUpperCase(),
              style: tt.labelMedium?.copyWith(color: scheme.onPrimary.withValues(alpha: 0.7))),
          const SizedBox(height: 8),
          Text(str.packHeroTitle,
              style: tt.displayLarge?.copyWith(color: scheme.onPrimary)),
          const SizedBox(height: 12),
          Text(str.packHeroSub,
              style: tt.bodyLarge?.copyWith(color: scheme.onPrimary.withValues(alpha: 0.85))),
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
                  style: OutlinedButton.styleFrom(foregroundColor: scheme.onPrimary),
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
class _NumbersGrid extends StatefulWidget {
  final SiteNumbers numbers;

  /// Cell aspect (w/h). 1.85 is the tuned mobile value; the narrow
  /// side-by-side hero pane passes a taller cell so the count-up number +
  /// label keep headroom (test-font AHEM glyphs exaggerate, but the layout
  /// must survive them — AGENTS lesson).
  final double aspectRatio;
  const _NumbersGrid({required this.numbers, this.aspectRatio = 1.85});

  @override
  State<_NumbersGrid> createState() => _NumbersGridState();
}

class _NumbersGridState extends State<_NumbersGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));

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
        label: str.packCapacity
      ),
      (target: n.printColors, suffix: '+', group: false, label: str.packPrintColors),
      (
        target: n.maxWebWidthMm,
        suffix: ' mm',
        group: true,
        label: str.packWebWidth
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
                    final curve = Interval(0.12 * i, 1,
                        curve: Curves.easeOutCubic);
                    final value =
                        (stat.target * curve.transform(_clock.value)).round();
                    final text = stat.group
                        ? '${_thousands(value)}${stat.suffix}'
                        : '$value${stat.suffix}';
                    return Text(text,
                        style: tt.titleLarge?.copyWith(color: scheme.secondary),
                        textDirection: TextDirection.ltr);
                  },
                ),
                Text(stat.label,
                    style: tt.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
      ],
    );
  }
}

/// The four-step line. Mobile: single stacked column. Tablet/desktop: two
/// balanced columns (even/odd split keeps top-to-bottom reading order);
/// content capped at the wide breakpoint.
class _ProcessGrid extends StatelessWidget {
  final List<ProcessStep> steps;
  final String locale;
  const _ProcessGrid({required this.steps, required this.locale});

  @override
  Widget build(BuildContext context) {
    final cards = [for (final s in steps) _ProcessCard(step: s, locale: locale)];
    return ResponsiveLayoutBuilder(
      builder: (context, size) {
        if (size == WindowSize.mobile) {
          return Column(children: cards);
        }
        return AdawyContentWidth(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: [for (var i = 0; i < cards.length; i += 2) cards[i]])),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(children: [for (var i = 1; i < cards.length; i += 2) cards[i]])),
            ],
          ),
        );
      },
    );
  }
}

class _ProcessCard extends StatelessWidget {
  final ProcessStep step;
  final String locale;
  const _ProcessCard({required this.step, required this.locale});
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: scheme.secondary,
                  child: Text('${step.step}',
                      style: tt.labelMedium?.copyWith(color: scheme.onSecondary)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(step.title(locale), style: tt.titleMedium)),
              ],
            ),
            const SizedBox(height: 10),
            Text(step.desc(locale), style: tt.bodyMedium),
            const SizedBox(height: 6),
            Text(step.spec(locale),
                style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// Seamless auto-scrolling partner strip: content duplicated once and the
/// offset wraps at half the extent, so the loop has no visible seam.
class _PartnersMarquee extends StatefulWidget {
  final List<Partner> partners;
  const _PartnersMarquee({required this.partners});

  @override
  State<_PartnersMarquee> createState() => _PartnersMarqueeState();
}

class _PartnersMarqueeState extends State<_PartnersMarquee>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scroll = ScrollController();
  late final AnimationController _driver =
      AnimationController(vsync: this, duration: const Duration(days: 365))..repeat();
  Duration _last = Duration.zero;

  static const _pxPerSecond = 28.0;

  @override
  void initState() {
    super.initState();
    _driver.addListener(_tick);
  }

  void _tick() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final now = _driver.lastElapsedDuration;
    if (now == null) return;
    final delta = (now - _last).inMicroseconds / 1e6 * _pxPerSecond;
    _last = now;
    final half = _scroll.position.maxScrollExtent / 2;
    if (half <= 0) return;
    final next = _scroll.offset + delta;
    _scroll.jumpTo(next >= half ? next - half : next);
  }

  @override
  void dispose() {
    _driver.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = [...widget.partners, ...widget.partners];
    return SizedBox(
      height: 56,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: all.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => _PartnerChip(partner: all[i]),
      ),
    );
  }
}

class _PartnerChip extends StatelessWidget {
  final Partner partner;
  const _PartnerChip({required this.partner});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (partner.logoUrl != null) ...[
            SizedBox(
              width: 28,
              height: 28,
              child: AdawyProductImage(
                imageUrl: partner.logoUrl!,
                assetPrefixes: PackAssetPrefixes.table,
                fit: BoxFit.contain,
                errorWidget: (_, _, _) => Icon(Icons.storefront_rounded,
                    size: 20, color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(partner.name, style: tt.labelMedium),
        ],
      ),
    );
  }
}

class _ProductPreviewCard extends StatelessWidget {
  final PackProduct product;
  final String locale;
  final VoidCallback onTap;
  const _ProductPreviewCard({required this.product, required this.locale, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 180,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: AdawyProductImage(
                    imageUrl: product.imageUrl,
                    assetPrefixes: PackAssetPrefixes.table,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Container(
                      color: scheme.surfaceContainerHighest,
                      child: Icon(Icons.inventory_2_outlined,
                          size: 40, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name(locale), style: tt.titleSmall, maxLines: 1),
                    const SizedBox(height: 4),
                    Text(product.desc(locale),
                        style: tt.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClosingCta extends StatelessWidget {
  final Color background;
  final Color onPrimary;
  const _ClosingCta({required this.background, required this.onPrimary});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    return Container(
      color: background,
      padding: const EdgeInsets.all(24),
      child: AdawyContentWidth(
        child: Column(
          children: [
            Text(str.packCtaSection,
                style: tt.headlineSmall?.copyWith(color: onPrimary),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(str.packCtaSectionSub,
                style: tt.bodyMedium?.copyWith(color: onPrimary.withValues(alpha: 0.85)),
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go('/builder'),
              style: FilledButton.styleFrom(backgroundColor: onPrimary, foregroundColor: background),
              child: Text(str.packBuildYourBag),
            ),
          ],
        ),
      ),
    );
  }
}
