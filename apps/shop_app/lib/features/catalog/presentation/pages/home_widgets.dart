part of 'home_page.dart';

// SHOP-F3 private widgets of the marketing home  zero public surface.
// Part file per the §4.8 file-length cap: home_page.dart with everything
// inline would exceed the 500-line target (the page carries 7 bands); the
// marquee + the two cell types move here unchanged in behavior.

/// §10 hero marquee: linear, endless, 46 s per run (ShopMotion.marqueeRun);
/// always-left in BOTH locales  the strip is image-only, so forcing LTR
/// directionality keeps the motion leftward under RTL without mirroring
/// artifacts. STOPPED under reduced-motion (final state = a static strip,
/// mid-session toggle honored  pack PartnersMarquee precedent).
///
/// TEST-ZONE: the driver repeats FOREVER  `pumpAndSettle` never settles
/// while this widget is mounted. Page tests (the throwaway probe) use
/// bounded pump steps only.
class _HeroMarquee extends StatefulWidget {
  final List<Product> products;

  /// Page-level scroll controller. When supplied, the driver pauses while
  /// this strip is scrolled fully out of view and resumes on re-entry.
  /// Null = always runs (back-compat; pack PartnersMarquee precedent).
  final ScrollController? pageScroll;

  /// Which shell branch this marquee lives in (IMP-5a). With a shell's
  /// ActiveBranchScope above it, the driver idles while that scope names a
  /// DIFFERENT branch (this one hidden under the kept-alive IndexedStack)
  /// and runs when it matches. Null = not pinned, always runs (back-compat;
  /// no scope above + no pin = today's behavior).
  final int? branchIndex;

  const _HeroMarquee({
    required this.products,
    this.pageScroll,
    this.branchIndex,
  });

  @override
  State<_HeroMarquee> createState() => _HeroMarqueeState();
}

class _HeroMarqueeState extends State<_HeroMarquee>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scroll = ScrollController();

  /// The shell's active branch above this strip (IMP-5a); null when no
  /// shell scope surrounds it. Refreshed per dependency change — the
  /// re-evaluation hook on every branch switch.
  int? _scopeBranch;

  /// The one shared driver: fraction 0→1 over the 46 s run maps the offset
  /// onto EXACTLY one content copy's width, so the repeat's 46 s→0 reset is
  /// pixel-seamless (content[x] == content[x + copyWidth]).
  late final AnimationController _driver = AnimationController(
    vsync: this,
    duration: ShopMotion.marqueeRun,
  )..repeat();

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
  void didUpdateWidget(covariant _HeroMarquee oldWidget) {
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
    // §10 reduced-motion contract, checked per dependency change so a
    // mid-session accessibility toggle stops/restarts the strip.
    // Visibility gating rides the same path (pack PartnersMarquee precedent).
    // IMP-5a: the same dependency change also re-reads the branch signal —
    // the scope sits ABOVE the shell's IndexedStack, so a branch switch
    // re-runs this on both the visible and the hidden drivers.
    _scopeBranch = ActiveBranchScope.maybeOf(context);
    _updateDriver();
  }

  /// Pauses the driver when this strip is fully outside the page viewport
  /// and restarts it when it scrolls back in. No-op while on-screen.
  /// (pack PartnersMarquee._updateDriver precedent, verbatim logic; the
  /// hero's fraction-based tick needs no _last reset on resume.)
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
        _driver.repeat();
      }
    } else if (_driver.isAnimating) {
      _driver.stop();
    }
  }

  /// fraction(elapsed/46s) × one-copy-width. The copy width is MEASURED
  /// (total extent = 2 copies − the trailing separator), never derived from
  /// maxScrollExtent/2  the latter embeds the viewport width and breaks
  /// the seam. jumpTo clamps safely while dimensions settle.
  void _tick() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final elapsed = _driver.lastElapsedDuration;
    if (elapsed == null) return;
    final pos = _scroll.position;
    final copy = (pos.maxScrollExtent + pos.viewportDimension + 1) / 2;
    if (copy <= 0) return;
    final fraction =
        elapsed.inMicroseconds / ShopMotion.marqueeRun.inMicroseconds;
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
    final c = ShopSurface.of(context);
    final tiles = [...widget.products, ...widget.products];
    return Directionality(
      textDirection: TextDirection.ltr, // §10: always-left, image-only
      child: SizedBox(
        height: _marqueeTile,
        child: ListView.separated(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          // Auto-driven strip  manual drags would fight the per-tick jump.
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tiles.length,
          separatorBuilder: (_, _) =>
              Container(width: ShopSpace.hairline, color: c.line),
          itemBuilder: (_, i) => _tile(context, tiles[i], c),
        ),
      ),
    );
  }

  /// One 112 px product photo at 70 % opacity on the brand's raised fill.
  Widget _tile(BuildContext context, Product p, ShopSurfaceColors c) {
    return Opacity(
      opacity: 0.7,
      child: SizedBox(
        width: _marqueeTile,
        child: ColoredBox(
          color: c.surfaceRaised,
          child: AdawyProductImage(
            imageUrl: p.imagePath,
            fit: BoxFit.cover,
            cacheWidth: 200,
            errorWidget: (_, _, _) => Icon(
              Icons.inventory_2_rounded,
              color: c.inkMuted,
              size: 32,
            ),
          ),
        ),
      ),
    );
  }
}

/// The bestseller rail cell  the IDENTITY card's visual anatomy, HEROLESS
/// (W4B2 lesson: per-cell Heroes break the hero-tag pin; the related-shelf
/// precedent builds local cells instead  the identity ProductCard carries
/// an unconditional Hero and lives outside this session's ownership).
/// Anatomy (§8): square photo on surfaceRaised, body padding 16, name
/// (15/600) + bare mono code, mono formatMoney price + EGP/unit micro.
/// Deviations from the full card (disclosed): no badges (every rail item IS
/// a bestseller), no save button (visual-only toggle, no store), no add
/// button (the rail's callbacks are navigation-only per the brief).
class _RailCell extends StatelessWidget {
  final Product product;
  final double width;
  final VoidCallback onTap;

  const _RailCell({
    required this.product,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = product;
    final str = context.str;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    final name = str.productName(p.nameAr, p.nameEn);
    return SizedBox(
      width: width,
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: c.line)),
        child: Material(
          color: c.surface,
          child: InkWell(
            onTap: onTap,
            child: MediaQuery.withNoTextScaling(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ColoredBox(
                          color: c.surfaceRaised,
                          child: AdawyProductImage(
                            imageUrl: p.imagePath,
                            fit: BoxFit.cover,
                            cacheWidth: 300,
                            errorWidget: (_, _, _) => Container(
                              alignment: Alignment.center,
                              color: c.surfaceRaised,
                              child: Icon(
                                Icons.inventory_2_rounded,
                                color: c.inkMuted,
                                size: 40,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontFamily: bodyFamily,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  height: 1.375,
                                  color: c.ink,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              p.code,
                              style: TextStyle(
                                fontFamily: ShopFonts.mono,
                                fontSize: 11,
                                height: 1.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: c.inkFaint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          children: [
                            Text(
                              formatMoney(RetailStrategy().price(p)),
                              style: TextStyle(
                                fontFamily: ShopFonts.mono,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: c.ink,
                              ),
                            ),
                            Text(
                              '${str.egp} / ${str.unitLabel(p.unit)}',
                              style: TextStyle(
                                fontFamily: bodyFamily,
                                fontSize: 11,
                                height: 1.5,
                                color: c.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A category-grid cell (§8 category card): 4:3 photo on top, 24 padding,
/// title-style name with the mono count at the end, then 'View all →'.
/// Per-category summary copy is NOT in this session's l10n grant  the card
/// ships without it (disclosed). Hairline §7.2 grid membership: the cell
/// draws its end + bottom borders; [topRule]/[startRule] carry the grid's
/// own top/start rules on the edge-most cells (identityStartRule precedent).
class _CategoryCell extends StatelessWidget {
  final String category;
  final int count;
  final String imagePath;
  final bool topRule;
  final bool startRule;
  final VoidCallback onTap;

  const _CategoryCell({
    required this.category,
    required this.count,
    required this.imagePath,
    required this.topRule,
    required this.startRule,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    return Container(
      decoration: BoxDecoration(
        border: BorderDirectional(
          top: topRule ? BorderSide(color: c.line) : BorderSide.none,
          start: startRule ? BorderSide(color: c.line) : BorderSide.none,
          end: BorderSide(color: c.line),
          bottom: BorderSide(color: c.line),
        ),
      ),
      child: Material(
        color: c.surface,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ColoredBox(
                  color: c.surfaceRaised,
                  child: AdawyProductImage(
                    imageUrl: imagePath,
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                    errorWidget: (_, _, _) => Container(
                      alignment: Alignment.center,
                      color: c.surfaceRaised,
                      child: Icon(
                        Icons.category_rounded,
                        color: c.inkMuted,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            str.categoryLabel(category),
                            style: TextStyle(
                              fontFamily: bodyFamily,
                              // §8: title-style name  the page's type.title
                              // at cell scale reads oversized; the handoff
                              // "title style" resolves to the display family
                              // at 700 (kept fluid via ShopType.title).
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$count',
                          style: TextStyle(
                            fontFamily: ShopFonts.mono,
                            fontSize: 11,
                            height: 1.5,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                            color: c.inkFaint,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      str.homeViewAll,
                      style: TextStyle(
                        fontFamily: bodyFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                        color: c.inkMuted,
                      ),
                    ),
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
