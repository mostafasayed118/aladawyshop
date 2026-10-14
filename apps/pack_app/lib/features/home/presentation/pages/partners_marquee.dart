part of 'home_sections.dart';

/// Seamless auto-scrolling partner strip: content duplicated once and the
/// offset wraps at half the extent, so the loop has no visible seam.
class PartnersMarquee extends StatefulWidget {
  final List<Partner> partners;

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
  const PartnersMarquee({
    super.key,
    required this.partners,
    this.pageScroll,
    this.branchIndex,
  });

  @override
  State<PartnersMarquee> createState() => _PartnersMarqueeState();
}

class _PartnersMarqueeState extends State<PartnersMarquee>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scroll = ScrollController();

  /// The shell's active branch above this strip (IMP-5a); null when no
  /// shell scope surrounds it. Refreshed per dependency change — the
  /// re-evaluation hook on every branch switch.
  int? _scopeBranch;
  late final AnimationController _driver = AnimationController(
    vsync: this,
    duration: const Duration(days: 365),
  )..repeat();
  Duration _last = Duration.zero;

  static const _pxPerSecond = 28.0;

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
  void didUpdateWidget(covariant PartnersMarquee oldWidget) {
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
  /// motion-sickness trigger  the driver stays stopped and the strip is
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
    // restarts the driver when this branch becomes active again (with its
    // _last reset, so the resume offset stays seamless).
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
        _last = Duration.zero;
        _driver.repeat();
      }
    } else if (_driver.isAnimating) {
      _driver.stop();
    }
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
    widget.pageScroll?.removeListener(_updateDriver);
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
        itemBuilder: (_, i) => PartnerChip(partner: all[i]),
      ),
    );
  }
}

class PartnerChip extends StatelessWidget {
  final Partner partner;
  const PartnerChip({super.key, required this.partner});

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
                cacheWidth: 56,
                errorWidget: (_, _, _) => Icon(
                  Icons.storefront_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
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
