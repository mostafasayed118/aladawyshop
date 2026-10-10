import 'dart:async';

import 'package:flutter/material.dart';

import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

// SHOP-SPLASH-A — the approved Ink Pass timing table: ONE 1800ms controller;
// every animated element owns a [start, end] interval inside it. The exit
// (fade + 14px rise) rides 1600–1800ms; tap-to-skip jumps into the exit
// window and plays its 200ms tail; reduced motion retimes the whole pass to
// 600ms. (The wordmark itself is static by implementation — only the mark
// wipe, the red hairline and the underline carry intervals.)
const int _totalMs = 1800;
const int _markInMs = 200;
const int _markOutMs = 760;
const int _markFadeMs = 960;
const int _ruleInMs = 1230;
const int _ruleOutMs = 1490;
const int _exitInMs = 1600;

const int _reducedTotalMs = 600;
const int _reducedFadeMs = 200;
const int _skipTailMs = 200;

const double _markWidth = 96;
const double _markHeight = _markWidth * 92 / 148;
const double _wordWidth = 190;
const double _wordHeight = _wordWidth * 93 / 299;
const double _ruleWidth = _wordWidth * 0.46;
const double _ruleHeight = 2;
const double _markWordGap = 24;
const double _wordRuleGap = 12;
const double _exitRise = 14;

const String _markAsset = 'assets/brand/logo-mark-white.png';
const String _wordAsset = 'assets/brand/logo-wordmark-white.png';

/// Public seams for the upcoming splash test session — the lockup elements
/// are found by key, not by fragile asset/type finders.
const Key splashMarkKey = ValueKey<String>('splashMarkKey');
const Key splashWordmarkKey = ValueKey<String>('splashWordmarkKey');
const Key splashRuleKey = ValueKey<String>('splashRuleKey');

/// SHOP-SPLASH-B: the splash is a COLD-START affordance — a normal root
/// boot enters '/' (some hosts report an empty default route) and gets the
/// overlay; a cold-start deep link (any other default route) goes straight
/// to its destination with no splash. Pure predicate, unit-tested standalone.
bool splashForColdEntry(String defaultRouteName) =>
    defaultRouteName.isEmpty || defaultRouteName == '/';

/// The wipe-reveal math as a PUBLIC pure seam (asserted directly by the
/// splash tests): at wipe progress [t] the visible region is the t-fraction
/// of the asset — growing from the RIGHT edge leftward in RTL, mirrored from
/// the LEFT edge in LTR. [_WipeClipper] delegates here (same math, same
/// call path — rendered output unchanged).
Rect splashWipeRect({
  required double t,
  required bool rtl,
  required Size size,
}) => rtl
    ? Rect.fromLTRB((1 - t) * size.width, 0, size.width, size.height)
    : Rect.fromLTRB(0, 0, t * size.width, size.height);

/// The Ink Pass splash as a BOOT OVERLAY (SHOP-SPLASH-B — no route, no
/// navigation): the router boots straight to the real destination, which
/// builds BENEATH this overlay while the pass plays. The overlay fades
/// itself away over the now-live surface during 1600–1800ms and only then
/// reports [onCompleted] so the host unmounts it. Tapping skips through the
/// same exit; reduced motion plays the 600ms retime.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _totalMs),
  );

  late final CurvedAnimation _markWipe = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _markInMs / _totalMs,
      _markOutMs / _totalMs,
      curve: Curves.easeOutCubic,
    ),
  );
  late final CurvedAnimation _markLineFade = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _markOutMs / _totalMs,
      _markFadeMs / _totalMs,
      curve: Curves.easeOut,
    ),
  );
  late final CurvedAnimation _ruleScale = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _ruleInMs / _totalMs,
      _ruleOutMs / _totalMs,
      curve: Curves.easeOutCubic,
    ),
  );
  late final CurvedAnimation _exit = CurvedAnimation(
    parent: _controller,
    curve: Interval(_exitInMs / _totalMs, 1, curve: Curves.easeOut),
  );
  late final CurvedAnimation _reducedFade = CurvedAnimation(
    parent: _controller,
    curve: Interval(0, _reducedFadeMs / _reducedTotalMs, curve: Curves.easeOut),
  );

  // SPLASH-LAG: pre-derived 1→0 opacity tracks — FadeTransition reads these
  // directly, so no per-frame `1 - x` math in builders and no Opacity-widget
  // saveLayer churn. Derived animations need no dispose.
  late final Animation<double> _exitFade =
      _exit.drive(Tween<double>(begin: 1, end: 0));
  late final Animation<double> _markLineOpacity =
      _markLineFade.drive(Tween<double>(begin: 1, end: 0));

  bool _reduced = false;
  bool _started = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduced = MediaQuery.disableAnimationsOf(context);
    _controller.duration = Duration(
      milliseconds: _reduced ? _reducedTotalMs : _totalMs,
    );
    // SPLASH-LAG: warm the two tiny brand PNGs concurrently with the first
    // frames — their first decode must never land mid-wipe (the classic
    // cold-start jank frame). Fire-and-forget: playback timing unchanged.
    unawaited(_precacheBrand(context));
    unawaited(_controller.forward());
  }

  /// Best-effort brand warm-up: a cache miss or failed decode must never
  /// break boot — the overlay still plays, worst case with one decode frame.
  Future<void> _precacheBrand(BuildContext context) async {
    try {
      await Future.wait(<Future<void>>[
        precacheImage(const AssetImage(_markAsset), context),
        precacheImage(const AssetImage(_wordAsset), context),
      ]);
    } catch (_) {
      // Intentionally silent (see above).
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatus)
      ..dispose();
    _markWipe.dispose();
    _markLineFade.dispose();
    _ruleScale.dispose();
    _exit.dispose();
    _reducedFade.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _complete();
  }

  void _skip() {
    if (_completed || _controller.status == AnimationStatus.completed) return;
    if (_reduced) {
      _controller.stop();
      _complete();
      return;
    }
    _controller
      ..stop()
      ..value = _exitInMs / _totalMs;
    unawaited(
      _controller.animateTo(
        1,
        duration: const Duration(milliseconds: _skipTailMs),
        curve: Curves.easeOut,
      ),
    );
  }

  /// Completion does NOT navigate — the host (app.dart) owns the boot
  /// surface; this only reports so the host can drop the overlay. The exit
  /// fade has already finished when the controller completes (and the skip
  /// path plays the same tail first), so the unmount is never visible.
  void _complete() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onCompleted();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      // SPLASH-LAG: the exit fade rides a FadeTransition (direct opacity
      // layer) instead of an Opacity widget (saveLayer every frame), and the
      // rise builder listens ONLY to the exit track (or the reduced fade) —
      // frames 0→1600ms build nothing: one static subtree. The lockup sits
      // behind a RepaintBoundary so the exit translate never repaints it.
      child: FadeTransition(
        opacity: _reduced ? _reducedFade : _exitFade,
        child: AnimatedBuilder(
          animation: _reduced ? _reducedFade : _exit,
          builder: (context, child) {
            final exitT = _reduced ? 0.0 : _exit.value;
            // The WHOLE overlay leaves — the approved lockup exit fade now
            // carries the charcoal surface with it, so the live boot surface
            // shows through as the pass ends (the lockup keeps its own rise).
            return ColoredBox(
              color: ShopBrand.charcoal,
              child: Center(
                child: Transform.translate(
                  offset: Offset(0, -_exitRise * exitT),
                  child: child,
                ),
              ),
            );
          },
          child: RepaintBoundary(
            child: _SplashLockup(
              reduced: _reduced,
              markWipe: _markWipe,
              markLineFade: _markLineFade,
              markLineOpacity: _markLineOpacity,
              ruleScale: _ruleScale,
            ),
          ),
        ),
      ),
    );
  }
}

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
              color: ShopBrand.red,
            ),
          ),
        ),
      ),
    );
  }
}
