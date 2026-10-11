part of 'splash_page.dart';

class _SplashLockup extends StatelessWidget {
  const _SplashLockup({
    required this.reduced,
    required this.markWipe,
    required this.markLineFade,
    required this.markLineOpacity,
    required this.ruleScale,
  });

  final bool reduced;
  final Animation<double> markWipe;
  final Animation<double> markLineFade;
  final Animation<double> markLineOpacity;
  final Animation<double> ruleScale;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (reduced) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            _markAsset,
            key: splashMarkKey,
            width: _markWidth,
            height: _markHeight,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: _markWordGap),
          _WordmarkStack(rule: _staticRule(rtl)),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WipedAsset(
          key: splashMarkKey,
          asset: _markAsset,
          width: _markWidth,
          height: _markHeight,
          wipe: markWipe,
          lineFade: markLineFade,
          lineOpacity: markLineOpacity,
          rtl: rtl,
        ),
        const SizedBox(height: _markWordGap),
        _WordmarkStack(
          rule: _UnderlineRule(
            key: splashRuleKey,
            scale: ruleScale,
            rtl: rtl,
          ),
        ),
      ],
    );
  }

  Widget _staticRule(bool rtl) => Align(
    alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      key: splashRuleKey,
      width: _ruleWidth,
      height: _ruleHeight,
      // B1: hardcoded brand token (owner-accepted exception).
      color: ShopBrand.red,
    ),
  );
}

class _WordmarkStack extends StatelessWidget {
  const _WordmarkStack({required this.rule});

  final Widget rule;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _wordWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            _wordAsset,
            key: splashWordmarkKey,
            width: _wordWidth,
            height: _wordHeight,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: _wordRuleGap),
          rule,
        ],
      ),
    );
  }
}

class _WipedAsset extends StatelessWidget {
  const _WipedAsset({
    super.key,
    required this.asset,
    required this.width,
    required this.height,
    required this.wipe,
    required this.lineFade,
    required this.lineOpacity,
    required this.rtl,
  });

  final String asset;
  final double width;
  final double height;
  final Animation<double> wipe;
  final Animation<double> lineFade;
  final Animation<double> lineOpacity;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    // SPLASH-LAG: scoped to the two tracks this subtree actually reads —
    // dormant before 200ms and after 960ms. The clip repaint is contained by
    // the RepaintBoundary, and the hairline fade is a FadeTransition (direct
    // opacity layer) instead of a per-frame Opacity saveLayer. Clip math and
    // the approved keys are untouched (pinned by splash_test.dart).
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[wipe, lineFade]),
      builder: (context, _) {
        final t = wipe.value;
        final frontier = rtl ? (1 - t) * width : t * width;
        final lineLeft = rtl ? frontier : frontier - _ruleHeight;
        final lineLeftClamped = lineLeft.clamp(0.0, width - _ruleHeight);
        return SizedBox(
          width: width,
          height: height,
          child: RepaintBoundary(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRect(
                    clipper: _WipeClipper(t: t, rtl: rtl),
                    child: Image.asset(asset, fit: BoxFit.contain),
                  ),
                ),
                if (t > 0 && lineFade.value < 1)
                  Positioned(
                    left: lineLeftClamped,
                    top: 0,
                    bottom: 0,
                    width: _ruleHeight,
                    child: FadeTransition(
                      opacity: lineOpacity,
                      // B1: hardcoded brand token (owner-accepted exception).
                      child: const ColoredBox(color: ShopBrand.red),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WipeClipper extends CustomClipper<Rect> {
  const _WipeClipper({required this.t, required this.rtl});

  final double t;
  final bool rtl;

  @override
  Rect getClip(Size size) => splashWipeRect(t: t, rtl: rtl, size: size);

  @override
  bool shouldReclip(_WipeClipper oldClipper) =>
      oldClipper.t != t || oldClipper.rtl != rtl;
}

class _UnderlineRule extends StatelessWidget {
  const _UnderlineRule({
    super.key,
    required this.scale,
    required this.rtl,
  });

  final Animation<double> scale;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final alignment = rtl ? Alignment.centerRight : Alignment.centerLeft;
    // SPLASH-LAG: the builder listens only to its own 1230–1490ms track —
    // dormant the rest of the pass. X-only scale is the approved look (the
    // 2px height never collapses), so no uniform ScaleTransition here.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: scale,
        builder: (context, _) => Align(
          alignment: alignment,
          child: Transform.scale(
            scaleX: scale.value,
            alignment: alignment,
            child: Container(
              width: _ruleWidth,
              height: _ruleHeight,
              // B1: hardcoded brand token (owner-accepted exception).
              color: ShopBrand.red,
            ),
          ),
        ),
      ),
    );
  }
}

/// SHOP-SPLASH-HANDOFF  the ANDROID continuity lockup: the native launch
/// screen shows ONLY the white wordmark, bottom-anchored inside a 190x143
/// (mdpi = logical) transparent PNG box (alpha-probe: zero opaque pixels
/// above y=84 in every density bucket), so frame 1 reproduces exactly that
/// box  the mark slot stays empty, the wordmark lands at the native screen
/// position, and the pass CONTINUES instead of restarting. The Ink Pass
/// signature (the red underline) then draws beneath the wordmark as a
/// Clip.none overlay: nothing reflows when it appears, so the lockup never
/// moves. The mark itself is not rendered on this path (the wipe intervals
/// are skipped by design); iOS/desktop keep the full wipe verbatim.
class _ContinuityLockup extends StatelessWidget {
  const _ContinuityLockup({required this.ruleScale});

  final Animation<double> ruleScale;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          key: splashLockupKey,
          width: _wordWidth,
          height: _contBoxHeight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: _contSlotHeight),
              const SizedBox(height: _markWordGap),
              Image.asset(
                _wordAsset,
                key: splashWordmarkKey,
                width: _wordWidth,
                height: _wordHeight,
                fit: BoxFit.contain,
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: _contBoxHeight + _wordRuleGap,
          child: _UnderlineRule(key: splashRuleKey, scale: ruleScale, rtl: rtl),
        ),
      ],
    );
  }
}
