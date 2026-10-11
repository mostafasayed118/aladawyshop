import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

part 'splash_lockup.dart';

// SHOP-SPLASH-A  the approved Ink Pass timing table: ONE 1800ms controller;
// every animated element owns a [start, end] interval inside it. The exit
// (fade + 14px rise) rides 1600–1800ms; tap-to-skip jumps into the exit
// window and plays its 200ms tail; reduced motion retimes the whole pass to
// 600ms. (The wordmark itself is static by implementation  only the mark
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

// SHOP-SPLASH-HANDOFF  the ANDROID continuity timing table (the brief's four
// explicit intervals: 200ms hold, 300ms underline draw, 150ms settle, 300ms
// exit; the wipe intervals are skipped on this path). The same ONE controller
// carries both interval sets  selection happens at state init, at build.
// (The brief's stated "~1.25s" total does not follow from its own four
// intervals  they sum to 950ms; the explicit intervals win. See report.)
const int _contTotalMs = 950;
const int _contRuleInMs = 200;
const int _contRuleOutMs = 500;
const int _contExitInMs = 650;

const double _markWidth = 96;
const double _markHeight = _markWidth * 92 / 148;
const double _wordWidth = 190;
const double _wordHeight = _wordWidth * 93 / 299;
const double _ruleWidth = _wordWidth * 0.46;
const double _ruleHeight = 2;
const double _markWordGap = 24;
const double _wordRuleGap = 12;
const double _exitRise = 14;

// SHOP-SPLASH-HANDOFF  the native splash_lockup.png geometry, reproduced:
// 190x143 mdpi (= logical) with the wordmark painted in the bottom rows
// (alpha-probe: opaque pixels only from y=84; the mark slot above is fully
// transparent). The continuity box is the mark-slot height + gap + wordmark
// height, dead-centered on both axes  the wordmark therefore lands at the
// native screen position to the pixel.
const double _contBoxHeight = _markHeight + _markWordGap + _wordHeight;
const double _contSlotHeight = _markHeight;

const String _markAsset = 'assets/brand/logo-mark-white.png';
const String _wordAsset = 'assets/brand/logo-wordmark-white.png';

/// Public seams for the upcoming splash test session  the lockup elements
/// are found by key, not by fragile asset/type finders.
const Key splashMarkKey = ValueKey<String>('splashMarkKey');
const Key splashWordmarkKey = ValueKey<String>('splashWordmarkKey');
const Key splashRuleKey = ValueKey<String>('splashRuleKey');

/// SHOP-SPLASH-HANDOFF: the continuity path's static lockup box (Android) —
/// the native 190x143 geometry, dead-centered; the wordmark renders fully
/// visible from frame 1 (no wipe, no clip) inside it.
const Key splashLockupKey = ValueKey<String>('splashLockupKey');

/// SHOP-SPLASH-B: the splash is a COLD-START affordance  a normal root
/// boot enters '/' (some hosts report an empty default route) and gets the
/// overlay; a cold-start deep link (any other default route) goes straight
/// to its destination with no splash. Pure predicate, unit-tested standalone.
bool splashForColdEntry(String defaultRouteName) =>
    defaultRouteName.isEmpty || defaultRouteName == '/';

/// The wipe-reveal math as a PUBLIC pure seam (asserted directly by the
/// splash tests): at wipe progress [t] the visible region is the t-fraction
/// of the asset  growing from the RIGHT edge leftward in RTL, mirrored from
/// the LEFT edge in LTR. [_WipeClipper] delegates here (same math, same
/// call path  rendered output unchanged).
Rect splashWipeRect({
  required double t,
  required bool rtl,
  required Size size,
}) => rtl
    ? Rect.fromLTRB((1 - t) * size.width, 0, size.width, size.height)
    : Rect.fromLTRB(0, 0, t * size.width, size.height);

/// SHOP-SPLASH-HANDOFF: decode-warms the two splash brand PNGs BEFORE the
/// first Flutter frame  the native launch screen still owns the display
/// until that frame, so the decode latency hides under it and frame 1 paints
/// the wordmark instantly (the continuity requirement: no blank frame at the
/// handoff). Called from main() before runApp, where no BuildContext exists
/// yet: resolves against the root bundle with an empty configuration  its
/// cache key matches the in-widget AssetImage lookups (each brand asset ships
/// as a single variant, so device pixel ratio does not change the key).
/// Best-effort: any failure is swallowed  the overlay still plays, worst
/// case with one decode frame (today's behavior).
Future<void> prewarmSplashBrand() async {
  const providers = <AssetImage>[
    AssetImage(_markAsset),
    AssetImage(_wordAsset),
  ];
  // E2: the two decodes run CONCURRENTLY  the sequential await pair paid
  // the second decode's full latency on the boot-critical path. Each warm
  // owns its own silent-failure contract, so Future.wait can never throw.
  await Future.wait(<Future<void>>[
    for (final provider in providers) _decodeWarm(provider),
  ]);
}

/// One brand decode, best-effort: a cache miss or failed decode must never
/// break boot  the overlay still plays, worst case with one decode frame.
Future<void> _decodeWarm(AssetImage provider) async {
  try {
    final stream = provider.resolve(ImageConfiguration.empty);
    final done = Completer<void>();
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, synchronousCall) {
        if (!done.isCompleted) done.complete();
      },
      onError: (Object error, StackTrace? stackTrace) {
        if (!done.isCompleted) done.complete();
      },
    );
    stream.addListener(listener);
    try {
      await done.future;
    } finally {
      stream.removeListener(listener);
    }
  } catch (_) {
    // Intentionally silent (see above).
  }
}

/// The Ink Pass splash as a BOOT OVERLAY (SHOP-SPLASH-B  no route, no
/// navigation): the router boots straight to the real destination, which
/// builds BENEATH this overlay while the pass plays. The overlay fades
/// itself away over the now-live surface and only then reports [onCompleted]
/// so the host unmounts it. Tapping skips through the same exit; reduced
/// motion plays the 600ms retime.
///
/// SHOP-SPLASH-HANDOFF: the overlay plays ONE of two sequences off the same
/// single controller. Android = CONTINUITY: the native launch screen's exact
/// wordmark surface (see [_ContinuityLockup]) holds, the red underline draws
/// beneath it, the exit fades the whole overlay  the wipe intervals are
/// skipped, so nothing blanks and nothing restarts from zero. Every other
/// platform (iOS, desktop, the Windows test harness) = the full Ink Pass
/// wipe, byte-identical to the pre-handoff behavior.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({
    super.key,
    required this.onCompleted,
    this.debugForceContinuity,
  });

  final VoidCallback onCompleted;

  /// SHOP-SPLASH-HANDOFF probe seam: null (production) lets the platform
  /// decide  Android → continuity, everything else → the full wipe.
  /// true/false force one path so the scratch probe (and a future splash
  /// test session) can pin each sequence on any host. Never set in app code.
  final bool? debugForceContinuity;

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
  late final CurvedAnimation _ruleScaleCurve = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _tRuleInMs / _tTotalMs,
      _tRuleOutMs / _tTotalMs,
      curve: Curves.easeOutCubic,
    ),
  );
  // SPLASH-LAG (P2): the underline rule's AnimatedBuilder rode the same
  // per-tick churn (its Interval clamps the value to 0.0 outside the
  // window)  gated to its window (full-wipe 1230-1490ms, continuity
  // 200-500ms); the lockup part files consume the gated track verbatim.
  late final Animation<double> _ruleScale = _GatedAnimation(_ruleScaleCurve);
  late final CurvedAnimation _exitCurve = CurvedAnimation(
    parent: _controller,
    curve: Interval(_tExitInMs / _tTotalMs, 1, curve: Curves.easeOut),
  );
  // SPLASH-LAG (P1): the exit tracks are VALUE-GATED  a CurvedAnimation
  // re-fires its listeners on EVERY parent-controller tick even while its
  // Interval clamps the value (the exit track sat at 0.0 for the whole
  // 1600ms lead-in), so the exit subtree rebuilt every frame of the 1800ms
  // pass. Gated, it rebuilds only while the curved value actually moves.
  late final Animation<double> _exit = _GatedAnimation(_exitCurve);
  late final CurvedAnimation _reducedFadeCurve = CurvedAnimation(
    parent: _controller,
    curve: Interval(0, _reducedFadeMs / _reducedTotalMs, curve: Curves.easeOut),
  );
  late final Animation<double> _reducedFade = _GatedAnimation(
    _reducedFadeCurve,
  );

  // SPLASH-LAG: pre-derived 1→0 opacity tracks  FadeTransition reads these
  // directly, so no per-frame `1 - x` math in builders and no Opacity-widget
  // saveLayer churn. Derived animations need no dispose.
  late final Animation<double> _exitFade =
      _exit.drive(Tween<double>(begin: 1, end: 0));
  late final Animation<double> _markLineOpacity =
      _markLineFade.drive(Tween<double>(begin: 1, end: 0));

  bool _reduced = false;
  bool _started = false;
  bool _completed = false;
  // E1/C4: the skip tail plays exactly once  a second tap (or a tap while
  // the tail animates) must be a no-op, never a rewind or a tail restart.
  bool _skipping = false;

  // SHOP-SPLASH-HANDOFF: the sequence is a cold-start constant read ONCE in
  // initState  Android carries the native lockup (continuity); iOS, desktop
  // and the Windows test harness play the full wipe (the pinned behavior).
  late bool _continuity;

  // SHOP-SPLASH-HANDOFF: the ACTIVE timing table  the shared controller's
  // intervals pick between the continuity table (Android) and the full-wipe
  // table (today's values, byte-identical). Read after initState pins
  // [_continuity]; the wipe-path tracks below stay hardcoded to the full-wipe
  // table because only that path ever renders them.
  int get _tTotalMs => _continuity ? _contTotalMs : _totalMs;
  int get _tRuleInMs => _continuity ? _contRuleInMs : _ruleInMs;
  int get _tRuleOutMs => _continuity ? _contRuleOutMs : _ruleOutMs;
  int get _tExitInMs => _continuity ? _contExitInMs : _exitInMs;

  @override
  void initState() {
    super.initState();
    _continuity = widget.debugForceContinuity ?? Platform.isAndroid;
    _controller.addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduced = MediaQuery.disableAnimationsOf(context);
    _controller.duration = Duration(
      milliseconds: _reduced ? _reducedTotalMs : _tTotalMs,
    );
    // SPLASH-LAG: warm the two tiny brand PNGs concurrently with the first
    // frames  their first decode must never land mid-wipe (the classic
    // cold-start jank frame). Fire-and-forget: playback timing unchanged.
    unawaited(_precacheBrand(context));
    unawaited(_controller.forward());
  }

  /// Best-effort brand warm-up: a cache miss or failed decode must never
  /// break boot  the overlay still plays, worst case with one decode frame.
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
    _ruleScaleCurve.dispose();
    _exitCurve.dispose();
    _reducedFadeCurve.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _complete();
  }

  void _skip() {
    // E1/C4: idempotent  the first skip commits the overlay to the exit
    // tail; every later tap is a no-op (no rewind, no restarted tail).
    if (_completed ||
        _skipping ||
        _controller.status == AnimationStatus.completed) {
      return;
    }
    if (_reduced) {
      _controller.stop();
      _complete();
      return;
    }
    _skipping = true;
    _controller.stop();
    // E1: jump to the exit window ONLY from BEFORE it  a tap already inside
    // the window must animate on from the current value, never rewind to the
    // window start (the overlay flashed back on).
    final exitPoint = _tExitInMs / _tTotalMs;
    if (_controller.value < exitPoint) _controller.value = exitPoint;
    unawaited(
      _controller.animateTo(
        1,
        duration: const Duration(milliseconds: _skipTailMs),
        curve: Curves.easeOut,
      ),
    );
  }

  /// Completion does NOT navigate  the host (app.dart) owns the boot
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
            // The WHOLE overlay leaves  the approved lockup exit fade now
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
            // SHOP-SPLASH-HANDOFF: the lockup subtree is selected at build —
            // reduced motion keeps today's static full lockup; Android gets
            // the continuity lockup (native wordmark surface, wipe skipped);
            // everything else the full wipe, byte-identical. The ternary
            // branches construct only the chosen path's animations.
            child: _reduced
                ? _SplashLockup(
                    reduced: true,
                    markWipe: _markWipe,
                    markLineFade: _markLineFade,
                    markLineOpacity: _markLineOpacity,
                    ruleScale: _ruleScale,
                  )
                : _continuity
                ? _ContinuityLockup(ruleScale: _ruleScale)
                : _SplashLockup(
                    reduced: false,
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

/// SPLASH-LAG (P1): an Animation proxy that re-fires its value listeners
/// ONLY when the wrapped animation's value actually changes, and forwards
/// status changes verbatim. A CurvedAnimation re-notifies on EVERY parent
/// tick even while its Interval holds the value constant  exactly the
/// churn the splash's per-tick builders must not pay outside their window.
/// Attached to the parent curve lazily (SDK proxy pattern): only while
/// somebody is listening, so it needs no dispose of its own.
class _GatedAnimation extends Animation<double>
    with
        AnimationLazyListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  _GatedAnimation(Animation<double> parent) {
    _parent = parent;
    _lastValue = parent.value;
  }

  late final Animation<double> _parent;
  late double _lastValue;

  @override
  double get value => _parent.value;

  @override
  AnimationStatus get status => _parent.status;

  @override
  void didStartListening() {
    _parent.addListener(_onParentTick);
    _parent.addStatusListener(_onParentStatus);
  }

  @override
  void didStopListening() {
    _parent.removeListener(_onParentTick);
    _parent.removeStatusListener(_onParentStatus);
  }

  void _onParentTick() {
    final value = _parent.value;
    if (value == _lastValue) return;
    _lastValue = value;
    notifyListeners();
  }

  void _onParentStatus(AnimationStatus status) => notifyStatusListeners(status);
}
