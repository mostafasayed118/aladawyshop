part of 'splash_page.dart';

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
