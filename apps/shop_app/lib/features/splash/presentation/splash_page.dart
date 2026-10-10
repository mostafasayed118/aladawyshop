import 'dart:async';

import 'package:flutter/material.dart';

import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

// SHOP-SPLASH-A — the approved Ink Pass timing table: ONE 1800ms controller;
// every element owns a [start, end] interval inside it. The exit (fade +
// 14px rise) rides 1600–1800ms; tap-to-skip jumps into the exit window and
// plays its 200ms tail; reduced motion retimes the whole pass to 600ms.
const int _totalMs = 1800;
const int _markInMs = 200;
const int _markOutMs = 760;
const int _markFadeMs = 960;
const int _wordInMs = 800;
const int _wordOutMs = 1180;
const int _wordFadeMs = 1380;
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
  late final CurvedAnimation _wordWipe = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _wordInMs / _totalMs,
      _wordOutMs / _totalMs,
      curve: Curves.easeOutCubic,
    ),
  );
  late final CurvedAnimation _wordLineFade = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _wordOutMs / _totalMs,
      _wordFadeMs / _totalMs,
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
    unawaited(_controller.forward());
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatus)
      ..dispose();
    _markWipe.dispose();
    _markLineFade.dispose();
    _wordWipe.dispose();
    _wordLineFade.dispose();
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
        curve: Curves.linear,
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
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final exitT = _reduced ? 0.0 : _exit.value;
          final opacity = _reduced ? _reducedFade.value : 1 - exitT;
          // The WHOLE overlay leaves — the approved lockup exit fade now
          // carries the charcoal surface with it, so the live boot surface
          // shows through as the pass ends (the lockup keeps its own rise).
          return Opacity(
            opacity: opacity,
            child: ColoredBox(
              color: ShopBrand.charcoal,
              child: Center(
                child: Transform.translate(
                  offset: Offset(0, -_exitRise * exitT),
                  child: child,
                ),
              ),
            ),
          );
        },
        child: _SplashLockup(
          controller: _controller,
          reduced: _reduced,
          markWipe: _markWipe,
          markLineFade: _markLineFade,
          wordWipe: _wordWipe,
          wordLineFade: _wordLineFade,
          ruleScale: _ruleScale,
        ),
      ),
    );
  }
}

class _SplashLockup extends StatelessWidget {
  const _SplashLockup({
    required this.controller,
    required this.reduced,
    required this.markWipe,
    required this.markLineFade,
    required this.wordWipe,
    required this.wordLineFade,
    required this.ruleScale,
  });

  final AnimationController controller;
  final bool reduced;
  final Animation<double> markWipe;
  final Animation<double> markLineFade;
  final Animation<double> wordWipe;
  final Animation<double> wordLineFade;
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
          controller: controller,
          asset: _markAsset,
          width: _markWidth,
          height: _markHeight,
          wipe: markWipe,
          lineFade: markLineFade,
          rtl: rtl,
        ),
        const SizedBox(height: _markWordGap),
        _WordmarkStack(
          rule: _UnderlineRule(
            key: splashRuleKey,
            controller: controller,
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
    required this.controller,
    required this.asset,
    required this.width,
    required this.height,
    required this.wipe,
    required this.lineFade,
    required this.rtl,
  });

  final AnimationController controller;
  final String asset;
  final double width;
  final double height;
  final Animation<double> wipe;
  final Animation<double> lineFade;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = wipe.value;
        final frontier = rtl ? (1 - t) * width : t * width;
        final lineLeft = rtl ? frontier : frontier - _ruleHeight;
        final lineLeftClamped = lineLeft.clamp(0.0, width - _ruleHeight);
        return SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRect(
                  clipper: _WipeClipper(t: t, rtl: rtl),
                  child: Image.asset(asset, fit: BoxFit.contain),
                ),
              ),
              if (t > 0)
                Positioned(
                  left: lineLeftClamped,
                  top: 0,
                  bottom: 0,
                  width: _ruleHeight,
                  child: Opacity(
                    opacity: 1 - lineFade.value,
                    child: const ColoredBox(color: ShopBrand.red),
                  ),
                ),
            ],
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
    required this.controller,
    required this.scale,
    required this.rtl,
  });

  final AnimationController controller;
  final Animation<double> scale;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final alignment = rtl ? Alignment.centerRight : Alignment.centerLeft;
    return AnimatedBuilder(
      animation: controller,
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
    );
  }
}
