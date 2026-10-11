import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_tokens.dart';
import 'adawy_logo.dart';

/// One pre-localized slide of [AdawyOnboardingPage]: title, body and the
/// tile icon. Copy is caller-owned (HARD RULE 1 — each app's l10n extension
/// builds these); the widget resolves only its own chrome labels
/// (skip / next / CTA) via `context.str` base getters.
class AdawyOnboardingSlide {
  final String title;
  final String body;
  final IconData icon;

  const AdawyOnboardingSlide({
    required this.title,
    required this.body,
    required this.icon,
  });
}

/// Shared cold-entry onboarding (ONBOARDING-S2c) — ONE widget for all Adawy
/// apps; content is injected pre-localized per app, so the widget itself
/// never touches app-specific l10n.
///
/// Adapted from the frozen demo's OnboardingPage (pattern source, never
/// edited): same anatomy — logo + skip row, paged slide column, dots,
/// full-width CTA — with two disclosed divergences:
/// (1) the dots indicator is HAND-ROLLED (AnimatedContainer) so the kit
/// carries no smooth_page_indicator dependency, and (2) the CTA on
/// non-last slides ADVANCES the pager (`str.next`) instead of leaving the
/// flow from every slide like the demo did; only the last slide's
/// `str.onboardingCta` hands over to [AdawyOnboardingPage.onDone].
///
/// Motion: demo timings on flutter_animate; reduced motion
/// (`MediaQuery.maybeDisableAnimationsOf`, the count-up grid's house
/// gating) renders the identical layout fully static — no effects, and
/// page changes jump instead of animating.
/// RTL: the CTA arrow flips via Transform.flip (direction-aware affordance).
/// Wide screens: the slide column caps at 480 — content-cap only, never a
/// second layout (responsive standard).
class AdawyOnboardingPage extends StatefulWidget {
  /// Pre-localized slides (the widget never calls app-specific l10n).
  final List<AdawyOnboardingSlide> slides;

  /// Skip OR last-slide CTA — the caller persists the seen-version and
  /// navigates to the app's post-entry destination.
  final VoidCallback onDone;

  const AdawyOnboardingPage({
    super.key,
    required this.slides,
    required this.onDone,
  });

  @override
  State<AdawyOnboardingPage> createState() => _AdawyOnboardingPageState();
}

class _AdawyOnboardingPageState extends State<AdawyOnboardingPage> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _advance({required bool reduced}) {
    final page = _index + 1;
    if (reduced) {
      _controller.jumpToPage(page);
    } else {
      unawaited(
        _controller.animateToPage(
          page,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  Widget _ctaOrStatic({
    required BuildContext context,
    required bool reduced,
    required bool isLast,
    required AppStrings str,
  }) {
    final cta = FilledButton(
      onPressed: isLast ? widget.onDone : () => _advance(reduced: reduced),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(isLast ? str.onboardingCta : str.next),
          const SizedBox(width: 8),
          Transform.flip(
            flipX: Directionality.of(context) == TextDirection.rtl,
            child: const Icon(Icons.arrow_forward_rounded, size: 18),
          ),
        ],
      ),
    );
    return reduced
        ? cta
        : cta.animate().fadeIn(delay: 150.ms).slideY(begin: 0.2, end: 0);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // Reduced motion = static (house gating: adawy_count_up_grid.dart) —
    // identical layout, zero effects.
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isLast = _index == widget.slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  const AdawyLogo(showWordmark: true, size: 32),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text(str.skip),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                // Wide screens: content-cap only (responsive standard).
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: PageView.builder(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemCount: widget.slides.length,
                    itemBuilder: (_, i) {
                      final slide = widget.slides[i];
                      final iconTile = Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [scheme.primary, scheme.tertiary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(34),
                          boxShadow: [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.28),
                              blurRadius: 30,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Icon(
                          slide.icon,
                          size: 52,
                          color: scheme.onPrimary,
                        ),
                      );
                      final title = Text(
                        slide.title,
                        style: tt.headlineSmall,
                        textAlign: TextAlign.center,
                      );
                      final body = Text(
                        slide.body,
                        style: tt.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      );
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxxl),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            reduced
                                ? iconTile
                                : iconTile
                                      .animate(key: ValueKey('ob-$i'))
                                      .scale(
                                        duration: 550.ms,
                                        curve: Curves.easeOutBack,
                                      ),
                            const SizedBox(height: AppSpacing.xxl),
                            reduced
                                ? title
                                : title
                                      .animate()
                                      .fadeIn(delay: 100.ms)
                                      .slideY(begin: 0.12, end: 0),
                            const SizedBox(height: AppSpacing.md),
                            reduced
                                ? body
                                : body.animate().fadeIn(delay: 200.ms),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.slides.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? scheme.secondary
                            : scheme.outlineVariant,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: SizedBox(
                width: double.infinity,
                child: _ctaOrStatic(
                  context: context,
                  reduced: reduced,
                  isLast: isLast,
                  str: str,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
