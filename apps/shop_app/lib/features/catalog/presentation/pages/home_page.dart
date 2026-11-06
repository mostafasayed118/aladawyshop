import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/version/presentation/version_banner.dart';
import 'package:shop_app/features/version/presentation/version_required_sheet.dart';
import 'package:shop_app/features/version/version_gate.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';
import 'package:shop_app/shared/locale/locale_cubit.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

part 'home_widgets.dart';

/// §10 marquee tile: 112 px square at 70 % opacity, 1 px separators.
const double _marqueeTile = 112;

/// Rail cell width  the identity card's proportions at rail size.
const double _railCellWidth = 200;

/// SHOP-F3 HOME  the identity-native marketing home (handoff README §9-01
/// + §8 components). No flag-off design exists for the page itself (nothing
/// inside is flag-gated); its REACHABILITY is the router's job (SHOP-F3
/// route commit: /home carries this page only when SHOP_IDENTITY is on).
///
/// Surface sequence (§2.3): red hero → black stats → white categories →
/// black pricing-how → white bestseller rail → white trust → red closing
/// CTA. Copy rides the home* getters (mined verbatim from the handoff l10n
/// JSON); numbers are DATA (lines/categories counts via the CatalogCubit's
/// existing allProducts() seam  TASK 34-P5, no new query) except the 24h
/// stat, which is static copy per the brief.
///
/// W4B2 lesson (hero-tag pin): the rail cells are HOME-LOCAL and HEROLESS —
/// the identity ProductCard embeds an unconditional Hero and lives outside
/// this session's ownership, so the rail mirrors the card's visual anatomy
/// without per-cell Heroes (related-shelf precedent, _RelatedShelf).
class ShopHomePage extends StatefulWidget {
  const ShopHomePage({super.key, this.versionGate});

  /// TIPS-4: the force-update gate  optional constructor seam (house
  /// B4b-4 pattern). Null (production/router) resolves the app-lifetime
  /// singleton via GetIt; tests inject a gate over faked seams so no
  /// service locator and no platform channel is touched.
  final VersionGate? versionGate;

  @override
  State<ShopHomePage> createState() => _ShopHomePageState();
}

class _ShopHomePageState extends State<ShopHomePage> {
  /// The identity bottom bar's slot (shop_shell.dart: 56 px bar + 1 px top
  /// hairline)  subtracted so the hero fills full screen minus the header.
  static const double _barSlot = 57;

  static final ThemeData _watermarkTheme = ThemeData.dark();

  /// TASK 34-P5 seam: the stats, category grid, rail and marquee all read
  /// the ONE `allProducts()` future through the cubit (pages never touch
  /// `sl<ProductRepository>`); the error branch's retry re-assigns it.
  late Future<List<Product>> _products = context
      .read<CatalogCubit>()
      .allProducts();

  /// The hero's [How pricing works] anchor  ensureVisible target.
  final GlobalKey _pricingKey = GlobalKey();

  // Owned here so _HeroMarquee can pause its driver when scrolled
  // fully offscreen (see _HeroMarquee.pageScroll; pack PartnersMarquee
  // precedent).
  final ScrollController _pageScroll = ScrollController();

  /// TIPS-4: service edge  a constructor-passed gate ALWAYS wins (test
  /// fakes), otherwise resolve via GetIt (production).
  VersionGate get _gate => widget.versionGate ?? sl<VersionGate>();

  /// The hard sheet is mounted ONCE per home mount  navigating away and
  /// back re-arms it while the verdict is hard (a gate, not a suggestion).
  bool _hardShown = false;

  @override
  void initState() {
    super.initState();
    // TIPS-4: the gate is an app-lifetime singleton  listen while this
    // home mount lives; fire the single-shot load() AFTER the first frame
    // (fire-and-forget, never blocks boot); arm the hard sheet if a
    // previous mount already landed hard.
    _gate.state.addListener(_onGateStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_gate.load());
      _onGateStateChanged();
    });
  }

  /// HARD verdict -> the non-dismissible sheet (soft renders through the
  /// [VersionBanner] child; hard must not ALSO show the banner  the
  /// banner itself hides on every non-soft state).
  void _onGateStateChanged() {
    if (!_gate.isAndroid) return;
    if (!mounted || _hardShown) return;
    if (_gate.state.value != VersionGateState.hard) return;
    _hardShown = true;
    unawaited(VersionRequiredSheet.show(context, gate: _gate));
  }

  @override
  void dispose() {
    _pageScroll.dispose();
    _gate.state.removeListener(_onGateStateChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final mq = MediaQuery.of(context);
    final type = ShopType(isArabic: isAr, screenWidth: mq.size.width);
    return Scaffold(
      // L10N-MANDATE-2 (handoff §11 parity): the identity home joins the
      // catalog's AR/EN switch  same LocaleCubit.toggle + langToggle
      // label (no new getter).
      appBar: AdawyAppBar(
        title: str.shopTitle,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        actions: [
          IconButton(
            tooltip: str.langToggle,
            onPressed: () => context.read<LocaleCubit>().toggle(),
            icon: Text(
              str.langToggle,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      body: AdawyContentWidth(
        child: FutureBuilder<List<Product>>(
          future: _products,
          builder: (context, snap) {
            // UX-W4: pending/failed reads no longer paint the 0-lines /
            // 0-categories lie  the stats band (and every band below) only
            // ever sees a COMPLETED load (receipt-page idiom, same shape).
            if (snap.connectionState != ConnectionState.done) {
              return const AdawyLoadingView();
            }
            if (snap.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(str.commonErrorTitle),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.tonal(
                      onPressed: () => setState(
                        () => _products = context
                            .read<CatalogCubit>()
                            .allProducts(),
                      ),
                      child: Text(str.commonRetry),
                    ),
                  ],
                ),
              );
            }
            final products = snap.data ?? const <Product>[];
            // repo.all() orders bestsellers FIRST  the rail caps at 8 and
            // the marquee leads with the same merchandising order.
            final rail = products.where((p) => p.bestSeller).take(8).toList();
            final marquee = products.take(16).toList();
            return ListView(
              controller: _pageScroll,
              padding: EdgeInsets.zero,
              children: [
                // TIPS-4: the soft update banner rides the TOP of home
                // content (sync_banner idiom); zero-height shrink unless
                // the verdict is soft.
                VersionBanner(gate: _gate),
                _hero(context, type, mq, isAr, marquee),
                _statsBand(context, type, mq, products),
                _categoriesSection(context, type, mq, products),
                _pricingBand(context, type, mq),
                _railSection(context, type, mq, rail),
                _trustSection(context, type, mq),
                _closingCta(context, type, mq),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _hero(
    BuildContext context,
    ShopType type,
    MediaQueryData mq,
    bool isAr,
    List<Product> marqueeProducts,
  ) {
    final desktop = mq.size.width >= ShopSpace.lg;
    return ShopSurface.brand(
      // The ListView hands children unbounded height  IntrinsicHeight is
      // what lets the Spacer resolve: the hero lays out at exactly
      // max(minHeight, content), so the marquee pins to the band's bottom
      // edge when the copy is shorter than the viewport.
      // Brand slots resolve below this wrapper: the ancestor context still
      // sees the field surface, so read them from the inner context.
      child: Builder(
        builder: (innerContext) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  mq.size.height -
                  mq.padding.top -
                  ShopSpace.headerHeight -
                  _barSlot -
                  mq.padding.bottom,
            ),
            child: IntrinsicHeight(
              child: Stack(
                children: [
                  // Wide (desktop): the mark becomes a REAL right pane and
                  // the copy keeps a readable measure. Below desktop the
                  // historical full-bleed watermark stays byte-identical.
                  if (!desktop) _watermark(context, mq.size.width),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      ShopSpace.gutter(mq.size.width),
                      ShopSpace.section(mq.size.width),
                      ShopSpace.gutter(mq.size.width),
                      0,
                    ),
                    child: desktop
                        // RESPONSIVE (2026-11-06): editorial two-pane hero
                        //  copy 5 : mark 7, copy capped at a reading
                        // measure so a 1440 headline never runs the width.
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 640,
                                  ),
                                  child: _heroCopy(context, type, isAr),
                                ),
                              ),
                              Expanded(
                                flex: 7,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: AppSpacing.xl,
                                  ),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: ShopBrandMark(
                                      size: (mq.size.width * 0.22).clamp(
                                        180.0,
                                        320.0,
                                      ),
                                      // The hero band is the brand surface
                                      // (dark in both themes)  the white
                                      // mark is the sanctioned pair.
                                      variant: ShopBrandMarkVariant.onDark,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _heroCopy(context, type, isAr),
                              const Spacer(),
                            ],
                          ),
                  ),
                  PositionedDirectional(
                    bottom: 0,
                    start: 0,
                    end: 0,
                    child: _HeroMarquee(
                      products: marqueeProducts,
                      pageScroll: _pageScroll,
                      // IMP-5a: this page IS shell branch 0 (router.dart) —
                      // the driver idles while another tab shows.
                      branchIndex: 0,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// The hero's editorial copy block (eyebrow → headline → lead → CTAs →
  /// scroll cue)  one source for the mobile column and the desktop pane.
  Widget _heroCopy(BuildContext context, ShopType type, bool isAr) {
    final str = context.str;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isAr ? str.homeEyebrow : str.homeEyebrow.toUpperCase(),
          style: type.eyebrow.copyWith(color: ShopSurface.of(context).inkFaint),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(str.homeHeadline, style: type.display),
        const SizedBox(height: AppSpacing.lg),
        Text(
          str.homeLead,
          style: type.body.copyWith(color: ShopSurface.of(context).ink),
        ),
        const SizedBox(height: AppSpacing.xl),
        // §8: on red the primary inverts  WHITE fill, red label.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ShopSurface.of(context).signal,
                foregroundColor: ShopSurface.of(context).signalInk,
                minimumSize: const Size(0, ShopSize.touchTarget),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
              ),
              onPressed: _openCatalog,
              child: _ctaLabel(context, str.homeBrowseCta, isAr),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: ShopSurface.of(context).ink,
                backgroundColor: Colors.transparent,
                side: BorderSide(color: ShopSurface.of(context).lineControl),
                minimumSize: const Size(0, ShopSize.touchTarget),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
              ),
              onPressed: () {
                final box = _pricingKey.currentContext;
                if (box == null) return;
                Scrollable.ensureVisible(box);
              },
              child: Text(str.homePricingCta),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: Text(
            isAr ? str.homeScroll : str.homeScroll.toUpperCase(),
            style: type.eyebrow.copyWith(
              color: ShopSurface.of(context).inkFaint,
            ),
          ),
        ),
      ],
    );
  }

  /// The big faint mark bleeding off the inline-end edge (handoff
  /// MarkWatermark: width*0.7 clamp 448, end −12 %, opacity 0.14). The
  /// bundled [ShopBrandMark] sits in the same dark local theme the hero band
  /// speaks  the white mark renders legibly at watermark opacity.
  Widget _watermark(BuildContext context, double width) {
    final size = (width * 0.7).clamp(0.0, 448.0);
    return PositionedDirectional(
      end: -size * 0.12,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Center(
          child: Opacity(
            opacity: 0.14,
            child: Theme(
              data: _watermarkTheme,
              child: ShopBrandMark(size: size),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ctaLabel(BuildContext context, String label, bool isAr) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label),
      const SizedBox(width: AppSpacing.sm),
      Icon(
        isAr ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
        size: ShopSize.icon,
      ),
    ],
  );

  Widget _statsBand(
    BuildContext context,
    ShopType type,
    MediaQueryData mq,
    List<Product> products,
  ) {
    final str = context.str;
    final lines = products.length;
    final cats = products.map((p) => p.category).toSet().length;
    final stats = <(String, String)>[
      ('$lines', str.homeStatLines),
      ('$cats', str.homeStatCategories),
      // 24h is static copy per the brief (the quote SLA, not a data point).
      (str.homeStat24h, str.homeStatSameDay),
    ];
    return ShopSurface.field(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: ShopSpace.gutter(mq.size.width),
          vertical: ShopSpace.section(mq.size.width),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= ShopSpace.sm;
            final blocks = [
              for (final (value, label) in stats)
                _statBlock(context, type, value, label),
            ];
            if (!wide) {
              return Column(
                children: [
                  for (var i = 0; i < blocks.length; i++) ...[
                    if (i > 0)
                      Container(
                        height: ShopSpace.hairline,
                        color: ShopSurface.of(context).line,
                      ),
                    blocks[i],
                  ],
                ],
              );
            }
            return IntrinsicHeight(
              // stretch needs a BOUNDED height (ListView children are
              // unbounded)  IntrinsicHeight sizes the row to its tallest
              // block so the 1 px separators span it.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < blocks.length; i++) ...[
                    if (i > 0)
                      Container(
                        width: ShopSpace.hairline,
                        color: ShopSurface.of(context).line,
                      ),
                    Expanded(child: blocks[i]),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _statBlock(
    BuildContext context,
    ShopType type,
    String value,
    String label,
  ) {
    final c = ShopSurface.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: type.stat.copyWith(color: c.ink)),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: type.bodySm.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }

  Widget _categoriesSection(
    BuildContext context,
    ShopType type,
    MediaQueryData mq,
    List<Product> products,
  ) {
    final str = context.str;
    // Distinct categories in the shelf's sorted order (the catalog filter
    // chips' own order  state.categories sorts the same set), each with
    // its row count and a representative bundled photo (first row of the
    // category in repo order  bestsellers lead).
    final counts = <String, int>{};
    final image = <String, String>{};
    for (final p in products) {
      counts[p.category] = (counts[p.category] ?? 0) + 1;
      image.putIfAbsent(p.category, () => p.imagePath);
    }
    final cats = counts.keys.toList()..sort();
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ShopSpace.gutter(mq.size.width),
        vertical: ShopSpace.section(mq.size.width),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            str.homeCategoriesEyebrow(cats.length),
            style: type.eyebrow.copyWith(
              color: ShopSurface.of(context).inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(str.homeCategoriesHeadline, style: type.headline),
          const SizedBox(height: AppSpacing.sm),
          Text(
            str.homeCategoriesLead,
            style: type.body.copyWith(color: ShopSurface.of(context).inkMuted),
          ),
          const SizedBox(height: AppSpacing.xl),
          _categoryGrid(context, cats, counts, image),
        ],
      ),
    );
  }

  /// §7.2 category grid: 1 col phone / 2 from sm / 3 from lg, cells sharing
  /// 1 px `line` borders (§7.2 signature  every cell draws its end and
  /// bottom border, the grid's first row draws the top).
  /// FIX-WAVE B-3: the column count is a LOCAL decision  LayoutBuilder on
  /// the grid's OWN constraints (about_page _textColumns precedent), not
  /// the window width (mq.size.width). Same sm/lg thresholds, so the count
  /// is unchanged at phone/tablet/desktop band centers.
  Widget _categoryGrid(
    BuildContext context,
    List<String> cats,
    Map<String, int> counts,
    Map<String, String> image,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= ShopSpace.lg
            ? 3
            : (width >= ShopSpace.sm ? 2 : 1);
        // Cells draw their own end+bottom borders (§7.2)  NO separator
        // widgets between cells/rows (each would double the line to 2 px).
        // IntrinsicHeight bounds the row (stretch + unbounded ListView child
        // would throw); the 4:3 photo makes every cell's intrinsic height
        // width-driven, so rows stay uniform.
        Widget row(List<String> cells, {bool top = false}) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cells.length; i++)
                Expanded(
                  child: _CategoryCell(
                    category: cells[i],
                    count: counts[cells[i]] ?? 0,
                    imagePath: image[cells[i]] ?? '',
                    topRule: top,
                    startRule: i == 0,
                    onTap: _openCatalog,
                  ),
                ),
            ],
          ),
        );
        final rows = <Widget>[];
        for (var i = 0; i < cats.length; i += columns) {
          final chunk = cats.sublist(
            i,
            (i + columns) <= cats.length ? i + columns : cats.length,
          );
          // A short trailing row simply stretches its cells wider (Expanded)
          //  never a duplicated cell.
          rows.add(row(chunk, top: i == 0));
        }
        return Column(children: rows);
      },
    );
  }

  Widget _pricingBand(BuildContext context, ShopType type, MediaQueryData mq) {
    final str = context.str;
    final steps = <(String, String)>[
      (str.homeStep1Title, str.homeStep1Body),
      (str.homeStep2Title, str.homeStep2Body),
      (str.homeStep3Title, str.homeStep3Body),
      (str.homeStep4Title, str.homeStep4Body),
    ];
    return ShopSurface.field(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: ShopSpace.gutter(mq.size.width),
          vertical: ShopSpace.section(mq.size.width),
        ),
        child: Column(
          key: _pricingKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(str.homePricingHeadline, style: type.headline),
            const SizedBox(height: AppSpacing.md),
            Text(
              str.homePricingLead,
              style: type.body.copyWith(
                color: ShopSurface.of(context).inkMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= ShopSpace.md;
                if (!wide) {
                  return Column(
                    children: [
                      for (var i = 0; i < steps.length; i++)
                        _step(context, type, i + 1, steps[i].$1, steps[i].$2),
                    ],
                  );
                }
                return Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _step(
                            context,
                            type,
                            1,
                            steps[0].$1,
                            steps[0].$2,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xl),
                        Expanded(
                          child: _step(
                            context,
                            type,
                            2,
                            steps[1].$1,
                            steps[1].$2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _step(
                            context,
                            type,
                            3,
                            steps[2].$1,
                            steps[2].$2,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xl),
                        Expanded(
                          child: _step(
                            context,
                            type,
                            4,
                            steps[3].$1,
                            steps[3].$2,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// One step: 1 px top rule, mono 01–04 (LATIN  the digits decision),
  /// 18/600 title, 14 muted body (about page's serve-item anatomy).
  Widget _step(
    BuildContext context,
    ShopType type,
    int n,
    String title,
    String body,
  ) {
    final c = ShopSurface.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('0$n', style: type.eyebrow.copyWith(color: c.inkFaint)),
          const SizedBox(height: AppSpacing.sm),
          Text(title, style: type.stepTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: type.bodySm.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }

  Widget _railSection(
    BuildContext context,
    ShopType type,
    MediaQueryData mq,
    List<Product> rail,
  ) {
    final str = context.str;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: ShopSpace.section(mq.size.width)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ShopSpace.gutter(mq.size.width),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  str.homeRailEyebrow,
                  style: type.eyebrow.copyWith(
                    color: ShopSurface.of(context).inkFaint,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(str.homeRailHeadline, style: type.headline),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (rail.isNotEmpty)
            // TEST-ZONE: the marquee aside, this rail is static  but the
            // identity cells are plain boxes; no ticker here. pumpAndSettle
            // stays forbidden page-wide while the hero marquee runs.
            SizedBox(
              height: 320,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: ShopSpace.gutter(mq.size.width),
                ),
                itemCount: rail.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, i) => _RailCell(
                  product: rail[i],
                  width: _railCellWidth,
                  onTap: () => context.push('/home/product/${rail[i].code}'),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ShopSpace.gutter(mq.size.width),
              vertical: AppSpacing.lg,
            ),
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: ShopSurface.of(context).ink,
              ),
              onPressed: _openCatalog,
              child: _ctaLabel(
                context,
                str.homeViewAll,
                Directionality.of(context) == TextDirection.rtl,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trustSection(BuildContext context, ShopType type, MediaQueryData mq) {
    final str = context.str;
    final points = <(String, String)>[
      (str.homeTrust1Title, str.homeTrust1Body),
      (str.homeTrust2Title, str.homeTrust2Body),
      (str.homeTrust3Title, str.homeTrust3Body),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ShopSpace.gutter(mq.size.width),
        0,
        ShopSpace.gutter(mq.size.width),
        ShopSpace.section(mq.size.width),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            str.homeTrustEyebrow,
            style: type.eyebrow.copyWith(
              color: ShopSurface.of(context).inkFaint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(str.homeTrustHeadline, style: type.headline),
          const SizedBox(height: AppSpacing.sm),
          Text(
            str.homeTrustLead,
            style: type.body.copyWith(color: ShopSurface.of(context).inkMuted),
          ),
          const SizedBox(height: AppSpacing.xl),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= ShopSpace.sm;
              if (!wide) {
                return Column(
                  children: [
                    for (var i = 0; i < points.length; i++)
                      _trustPoint(context, type, points[i].$1, points[i].$2),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < points.length; i++) ...[
                    if (i > 0) const SizedBox(width: AppSpacing.xl),
                    Expanded(
                      child: _trustPoint(
                        context,
                        type,
                        points[i].$1,
                        points[i].$2,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _trustPoint(
    BuildContext context,
    ShopType type,
    String title,
    String body,
  ) {
    final c = ShopSurface.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: type.stepTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: type.bodySm.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }

  Widget _closingCta(BuildContext context, ShopType type, MediaQueryData mq) {
    final str = context.str;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    return ShopSurface.brand(
      // Brand slots resolve below this wrapper: the ancestor context still
      // sees the field surface, so read them from the inner context.
      child: Builder(
        builder: (innerContext) {
          final c = ShopSurface.of(innerContext);
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ShopSpace.gutter(mq.size.width),
              vertical: ShopSpace.section(mq.size.width),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(str.homeCtaHeadline, style: type.headline),
                const SizedBox(height: AppSpacing.md),
                Text(str.homeCtaBody, style: type.body.copyWith(color: c.ink)),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  style: FilledButton.styleFrom(
                    // On red the primary inverts: WHITE fill, red label (§2.2).
                    backgroundColor: c.signal,
                    foregroundColor: c.signalInk,
                    minimumSize: const Size(0, ShopSize.touchTarget),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  onPressed: _openCatalog,
                  child: _ctaLabel(context, str.homeCtaButton, isAr),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Flag-ON navigation: the catalog lives at /home/catalog when this page
  /// is reachable (the route exists only behind SHOP_IDENTITY  the page
  /// itself is never built with the flag off).
  void _openCatalog() => context.go('/home/catalog');
}
