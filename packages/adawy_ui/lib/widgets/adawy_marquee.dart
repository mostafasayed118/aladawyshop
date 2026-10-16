import 'package:flutter/material.dart';

import '../src/visibility/active_branch_scope.dart';

/// Auto-scrolling strip of repeated items — the shared home-strip driver
/// (W3 extraction of pack's PartnersMarquee + shop's _HeroMarquee): two
/// motion modes, selected by constructor, both ported VERBATIM.
///
/// * MODE A ([pxPerSecond]): a 365-day repeating driver advances the strip
///   by `elapsed delta × pxPerSecond` (`_last` accumulation) and wraps the
///   offset at HALF the total extent, so the loop has no visible seam —
///   pack_app PartnersMarquee, verbatim.
/// * MODE B ([runDuration]): a driver repeating over [runDuration] maps
///   `fraction(elapsed / runDuration)` onto EXACTLY one MEASURED content
///   copy `((maxScrollExtent + viewportDimension + 1) / 2)`, so the
///   repeat's period reset is pixel-seamless — shop_app _HeroMarquee,
///   verbatim.
///
/// The two motion models DIFFER by design and both stay verbatim — do NOT
/// unify them; that would change visible motion. Exactly one of
/// [pxPerSecond] / [runDuration] must be supplied.
///
/// Shared behavior (both originals, merged): the driver pauses while
/// [pageScroll] reports the strip fully out of view and resumes on
/// re-entry (null controller = always runs, back-compat); with an
/// [ActiveBranchScope] above and [branchIndex] pinned, the driver idles
/// while the scope names a DIFFERENT branch; [MediaQuery.disableAnimations]
/// stops it entirely (reduced motion = a static, manually scrollable
/// strip; mid-session toggles honored via didChangeDependencies).
///
/// TEST-ZONE: the driver repeats FOREVER — `pumpAndSettle` never settles
/// while this widget is mounted. Both apps' suites rely on this; use
/// bounded pump steps only.
class AdawyMarquee extends StatefulWidget {
  /// Items PER COPY — the kit renders [itemCount] × 2 tiles so the mode A
  /// wrap / mode B copy fraction loop seamlessly.
  final int itemCount;

  /// Builds one tile; [i] runs over `[0, itemCount)` (the kit appends the
  /// second copy itself).
  final IndexedWidgetBuilder itemBuilder;

  final double height;
  final EdgeInsetsGeometry padding;

  /// Builds the gap between tiles (pack: a 10 px box; shop: a hairline).
  final WidgetBuilder separatorBuilder;

  /// Strip physics: null = the platform default (manual drag allowed,
  /// pack); mode B callers pass NeverScrollableScrollPhysics (an
  /// auto-driven strip must not fight manual drags).
  final ScrollPhysics? physics;

  /// Force LTR directionality for the strip (shop's always-left,
  /// image-only hero under RTL); false = inherit ambient direction (pack).
  final bool forceLtr;

  /// MODE A: constant speed in logical px per second (pack: 28.0).
  final double? pxPerSecond;

  /// MODE B: one full content copy per [runDuration] (shop: 46 s).
  final Duration? runDuration;

  /// Page-level scroll controller. When supplied, the driver pauses while
  /// this strip is scrolled fully out of view and resumes on re-entry.
  /// Null = always runs (back-compat).
  final ScrollController? pageScroll;

  /// Which shell branch this strip lives in (IMP-5a). With the shell's
  /// ActiveBranchScope above it, the driver idles while that scope names a
  /// DIFFERENT branch (this one hidden under the kept-alive IndexedStack)
  /// and runs when it matches. Null = not pinned, always runs (back-compat;
  /// no scope above + no pin = today's behavior).
  final int? branchIndex;

  const AdawyMarquee({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    required this.padding,
    required this.separatorBuilder,
    this.physics,
    this.forceLtr = false,
    this.pxPerSecond,
    this.runDuration,
    this.pageScroll,
    this.branchIndex,
  }) : assert(
         (pxPerSecond == null) != (runDuration == null),
         'exactly one of pxPerSecond / runDuration',
       );

  @override
  State<AdawyMarquee> createState() => _AdawyMarqueeState();
}

class _AdawyMarqueeState extends State<AdawyMarquee>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scroll = ScrollController();

  /// The shell's active branch above this strip (IMP-5a); null when no
  /// shell scope surrounds it. Refreshed per dependency change — the
  /// re-evaluation hook on every branch switch.
  int? _scopeBranch;

  /// MODE A: 365-day driver (pack verbatim). MODE B: driver over
  /// [AdawyMarquee.runDuration] (shop verbatim).
  late final AnimationController _driver = AnimationController(
    vsync: this,
    duration: widget.pxPerSecond != null
        ? const Duration(days: 365)
        : widget.runDuration!,
  )..repeat();

  /// Mode A only: last elapsed mark for delta accumulation (mode B ticks
  /// from absolute elapsed and never reads this).
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _driver.addListener(_tick);
    widget.pageScroll?.addListener(_updateDriver);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateDriver();
    });
  }

  @override
  void didUpdateWidget(covariant AdawyMarquee oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageScroll != widget.pageScroll) {
      oldWidget.pageScroll?.removeListener(_updateDriver);
      widget.pageScroll?.addListener(_updateDriver);
      _updateDriver();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runtime accessibility toggle: stopping/starting here (not just in
    // initState) honors a mid-session reduced-motion switch.
    // IMP-5a: the same dependency change also re-reads the branch signal —
    // the scope sits ABOVE the shell's IndexedStack, so a branch switch
    // re-runs this on both the visible and the hidden drivers.
    _scopeBranch = ActiveBranchScope.maybeOf(context);
    _updateDriver();
  }

  /// Pauses the driver when this strip is fully outside the page viewport
  /// and restarts it when it scrolls back in. No-op while on-screen.
  ///
  /// R4-MOTION (reduced motion): a continuously running strip is a classic
  /// motion-sickness trigger — the driver stays stopped and the strip is
  /// plain manual scroll (it IS a ListView; nothing else changes).
  void _updateDriver() {
    if (MediaQuery.of(context).disableAnimations) {
      if (_driver.isAnimating) _driver.stop();
      return;
    }
    // IMP-5a: hidden under the shell's kept-alive IndexedStack — geometry
    // still measures "on-screen" for an unpainted branch, so the scroll-out
    // pause cannot catch it; the branch signal does. Same mechanics as the
    // scroll-out pause: stop here, and the visible-branch path below
    // restarts the driver when this branch becomes active again.
    final branch = widget.branchIndex;
    if (_scopeBranch != null && branch != null && _scopeBranch != branch) {
      if (_driver.isAnimating) _driver.stop();
      return;
    }
    final pageScroll = widget.pageScroll;
    final box = context.findRenderObject();
    if (pageScroll == null ||
        !pageScroll.hasClients ||
        box is! RenderBox ||
        !box.attached ||
        !box.hasSize) {
      return;
    }
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final view = View.of(context);
    final screenH = view.physicalSize.height / view.devicePixelRatio;
    final visible = bottom > 0 && top < screenH;
    if (visible) {
      if (!_driver.isAnimating) {
        // Mode A resume: reset the delta anchor so the strip resumes with
        // no leap (pack verbatim: `_last = Duration.zero` on resume).
        // Mode B ticks from absolute elapsed — no reset (shop verbatim,
        // never reads _last).
        if (widget.pxPerSecond != null) _last = Duration.zero;
        _driver.repeat();
      }
    } else if (_driver.isAnimating) {
      _driver.stop();
    }
  }

  void _tick() {
    if (widget.pxPerSecond != null) {
      _tickLinear();
    } else {
      _tickFractional();
    }
  }

  /// MODE A (pack PartnersMarquee._tick, verbatim): `_last`-delta ×
  /// [AdawyMarquee.pxPerSecond], wrap at half the total extent.
  void _tickLinear() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final now = _driver.lastElapsedDuration;
    if (now == null) return;
    final delta = (now - _last).inMicroseconds / 1e6 * widget.pxPerSecond!;
    _last = now;
    final half = _scroll.position.maxScrollExtent / 2;
    if (half <= 0) return;
    final next = _scroll.offset + delta;
    _scroll.jumpTo(next >= half ? next - half : next);
  }

  /// MODE B (shop _HeroMarqueeState._tick, verbatim with the run duration
  /// parameterized): fraction(elapsed / runDuration) × one-copy-width.
  /// The copy width is MEASURED (total extent = 2 copies − the trailing
  /// separator), never derived from maxScrollExtent/2 — the latter embeds
  /// the viewport width and breaks the seam. jumpTo clamps safely while
  /// dimensions settle.
  void _tickFractional() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final elapsed = _driver.lastElapsedDuration;
    if (elapsed == null) return;
    final pos = _scroll.position;
    final copy = (pos.maxScrollExtent + pos.viewportDimension + 1) / 2;
    if (copy <= 0) return;
    final fraction =
        elapsed.inMicroseconds / widget.runDuration!.inMicroseconds;
    _scroll.jumpTo(fraction * copy);
  }

  @override
  void dispose() {
    widget.pageScroll?.removeListener(_updateDriver);
    _driver.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strip = SizedBox(
      height: widget.height,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        physics: widget.physics,
        padding: widget.padding,
        itemCount: widget.itemCount * 2,
        separatorBuilder: (_, _) => widget.separatorBuilder(context),
        itemBuilder: (_, i) =>
            widget.itemBuilder(context, i % widget.itemCount),
      ),
    );
    if (!widget.forceLtr) return strip;
    return Directionality(
      // §10 (shop): always-left, image-only strip — forcing LTR keeps the
      // motion leftward under RTL without mirroring artifacts.
      textDirection: TextDirection.ltr,
      child: strip,
    );
  }
}
