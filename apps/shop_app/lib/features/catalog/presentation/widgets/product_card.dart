import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/utils/search_highlight.dart';

/// SHOP-W4B1 identity gate  per-file read of the SAME dart-define as
/// app.dart's `shopIdentity` (must mirror its defaultValue; a per-file const
/// avoids dragging the app/router import graph into every widget).
const bool _shopIdentity = bool.fromEnvironment(
  'SHOP_IDENTITY',
  defaultValue: true,
);

/// SHOP-CLIENT micro-fix: the old tint ladder was a hardcoded AR switch —
/// the same AR category keys (DB values, mirrored by str.categoryLabel) now
/// live in one const map of scheme-role pairs with a default fallback.
/// TINT-CODE (v12): the ladder keys off the STABLE `products.category_code`
/// column, never the seeded Arabic name (data-as-key coupling closed  a
/// renamed category keeps its code and its tint). Rows with a NULL/unknown
/// code  including 'العناية بالمنزل' (home_care), which never had a mapped
/// pair  ride the same default fallback as before.
enum _TintRole { primary, secondary, tertiary }

const Map<String, (_TintRole, _TintRole)> _tintByCategoryCode = {
  'tableware': (_TintRole.primary, _TintRole.tertiary),
  'bags_wrap': (_TintRole.secondary, _TintRole.primary),
  'foil_paper': (_TintRole.tertiary, _TintRole.secondary),
  'adhesives': (_TintRole.primary, _TintRole.secondary),
  'kitchen_tools': (_TintRole.secondary, _TintRole.tertiary),
};

Color _roleColor(_TintRole role, ColorScheme scheme) => switch (role) {
  _TintRole.primary => scheme.primary,
  _TintRole.secondary => scheme.secondary,
  _TintRole.tertiary => scheme.tertiary,
};

/// Tappable product card (grid cell). Tap → detail via `push` (wired by the
/// page) with a shared-element Hero flight on the photo; [+] adds to the
/// quote cart with on-card confirmation feedback.
///
/// CARD-UX (2026-10-03): (1) add-feedback  the + flips to a check for ~1s
/// with a selection haptic, because a silent tap read as "did it work?";
/// (2) bestSeller renders the SOLID pill vs newItem's bordered one  same
/// accent pills used to be visually indistinguishable; (3) retail mode
/// advertises the item's real wholesale price under the retail one (B2B
/// scanning without opening the detail page); (4) duplicate wholesale
/// signals removed (the photo pill stays, the price-row icon is gone);
/// (5) a hairline outline keeps white-background product photos from
/// vanishing into the light-mode surface; (6) the unit left the code line
/// (it already rides the price line); (7) one merged screen-reader label.
class ProductCard extends StatefulWidget {
  final Product product;
  final PriceStrategy strategy;

  /// Which tier is currently browsed  retail mode shows the wholesale
  /// hint for wholesale items; wholesale mode IS the hint (main price).
  final bool wholesaleTier;

  /// CATALOG-UX round 2: the live search query  when it matches the
  /// DISPLAYED name (Arabic-normalized), the matched characters highlight;
  /// null/empty = plain name (no query context, e.g. quote screens).
  final String? query;

  final VoidCallback onTap;
  final VoidCallback? onAdd;

  /// SHOP-W4B1 (identity branch only): §7.2 hairline grid  the GRID's start
  /// rule is carried by the start-most column's cells (they add the start
  /// hairline; every cell already draws end+bottom). Ignored when the
  /// identity flag is off; default false = standalone card use.
  final bool identityStartRule;

  const ProductCard({
    super.key,
    required this.product,
    required this.strategy,
    required this.onTap,
    this.wholesaleTier = false,
    this.query,
    this.onAdd,
    this.identityStartRule = false,
  });

  /// TINT-CODE (v12): [categoryCode] is the product's `category_code` —
  /// NULL/unknown codes resolve to the same default pair the old Arabic-name
  /// map's miss path used.
  static List<Color> tintFor(String? categoryCode, ColorScheme scheme) {
    final (a, b) =
        _tintByCategoryCode[categoryCode] ??
        (_TintRole.tertiary, _TintRole.primary);
    return [_roleColor(a, scheme), _roleColor(b, scheme)];
  }

  /// Shared-element tag for the card→detail photo flight.
  ///
  /// STABLE TAG SCHEME (R3): `'shop-product-<code>'`  the store code is the
  /// per-tenant unique product identifier and both flight ends key off it;
  /// the app is single-tenant per shell so one flat namespace is safe.
  static String heroTag(String code) => 'shop-product-$code';

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  /// Add-feedback state: true for ~0.9s after the tap (check icon), then
  /// reverts. The timer is cancelled in [dispose] so widget tests never
  /// end with a pending timer.
  bool _added = false;
  Timer? _addedRevert;

  /// SHOP-W4B1 identity save button: VISUAL toggle only  no favorites
  /// store exists yet (resets on rebuild). FIX-WAVE B-2: labeled via the
  /// plain 'Save' getter ([str.passkeyRenameSave], the semantically
  /// closest EXISTING string  frozen l10n, no new key).
  bool _saved = false;

  @override
  void dispose() {
    _addedRevert?.cancel();
    super.dispose();
  }

  void _handleAdd() {
    widget.onAdd?.call();
    // R3: the shared haptics vocabulary (medium impact  a louder "landed"
    // than the old selection tick; submit uses the heavier beat).
    AdawyHaptics.success();
    setState(() => _added = true);
    _addedRevert?.cancel();
    _addedRevert = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _added = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // SHOP-W4B1: identity branch first  flag OFF falls through to today's
    // widget untouched (byte-identical rendering).
    if (_shopIdentity) return _buildIdentity(context);
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? scheme.primary : scheme.secondary;
    // Solid-pill text color: must pair with the accent actually in use.
    final onAccent = dark ? scheme.onPrimary : scheme.onSecondary;
    final tint = ProductCard.tintFor(widget.product.categoryCode, scheme);
    final p = widget.product;
    // L10N-MANDATE-1: the Latin-digits money mandate routes the flag-off
    // line through W2's formatMoney + str.egp (identity house form).
    final priceLine =
        '${formatMoney(widget.strategy.price(p))} ${str.egp} / '
        '${str.unitLabel(p.unit)}';
    // CATALOG-UX round 2: the highlight range against the DISPLAYED name —
    // null when there is no query or the hit was on the code/other-language
    // name (the plain path keeps find.text and semantics untouched).
    final displayName = str.productName(p.nameAr, p.nameEn);
    final queryRange = (widget.query == null || widget.query!.trim().isEmpty)
        ? null
        : matchRange(displayName, widget.query!);
    return Semantics(
      container: true,
      label: str.productSemanticLabel(
        str.productName(p.nameAr, p.nameEn),
        priceLine,
      ),
      child: GlassCard(
        highlight: p.bestSeller,
        padding: const EdgeInsets.all(AppSpacing.md),
        // UXD1: the 0.70-aspect grid cell is FIXED  it cannot absorb
        // text-scaled line stacks (temp probe: 270px overflow @375 @2.0
        // AHEM, @1.0 clean). A FittedBox on the info column cannot engage
        // here (inflexible child = unbounded height, scaleDown never
        // fires), so the card's text scale clamps at 1.0  the identity
        // transform at the default scale (pixel-identical) and the same
        // effective ~1.0 rendering the audit's uniform-downscale option
        // converges to. House precedent: print home strip's
        // withClampedTextScaling on a fixed-height surface.
        child: MediaQuery.withNoTextScaling(
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Real shelf imagery (D1)  the photo is a square on top, sized to
                // the full cell width whenever the cell is tall enough, and it
                // claims ALL the free vertical space so the texts below never
                // overflow (flutter_test AHEM fonts are the worst case). Badges
                // are overlaid on the photo itself. cacheWidth: the bundled webp is
                // 600px; a card cell never needs more than ~300 decoded px.
                //
                // 2026-10-06 device fix: the photo used to be a `Flexible` that
                // split the free space 50/50 with the `Spacer` below it, so on a
                // real device the square collapsed to a small corner photo and the
                // top-left / bottom-right badges collided. Now it is `Expanded`
                // (claims all the free space) and the Stack wraps the photo  not
                // the slot  so the badges stay pinned to the image at any size.
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: Hero(
                              tag: ProductCard.heroTag(p.code),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                // CARD-UX polish: a light neutral "paper"
                                // behind the photo (dark mode only)  the
                                // white product-photo background reads as an
                                // intentional product tile (Amazon/Salla
                                // pattern), not a light cutout. Light mode
                                // stays pixel-identical (no paper).
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: dark
                                        ? scheme.surfaceContainerHighest
                                        : null,
                                  ),
                                  child: AdawyProductImage(
                                    imageUrl: p.imagePath,
                                    fit: BoxFit.cover,
                                    cacheWidth: 300,
                                    errorWidget: (_, _, _) => Container(
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: tint,
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.inventory_2_rounded,
                                        // SHOP-CLIENT micro-fix: token, not Colors.white
                                        // (hard rule 2)  the gradient is scheme roles.
                                        color: scheme.onPrimary,
                                        size: 40,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // CARD-UX: white-background shelf photos used to
                          // vanish into the light-mode card surface  a
                          // hairline token outline fences the photo. Dark mode
                          // keeps the glass-card border as the fence.
                          if (!dark)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                    border: Border.all(
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                         ],
                       ),
                     ),
                   ),
                 ),
                 // CARD-UX A (owner pick 2026-10-06): the badges LIVE UNDER
                 // THE PHOTO  overlays covered the product and read as
                 // slabs on dark. The slot is a FIXED-HEIGHT reserve on
                 // EVERY card (empty when badge-less) so the photo's
                 // Expanded space stays identical across all cards  the
                 // uniform-photo contract holds.
                 SizedBox(
                   height: 26,
                   // FittedBox(scaleDown), not a bare Row: AHEM test fonts
                   // render the pills ~3x wide (they hard-overflowed 64px
                   // in a Row)  scaleDown shrinks them to fit; on real
                   // devices they fit at 1:1 = identical rendering.
                   child: (p.bestSeller || p.isNew || p.isWholesaleItem)
                       ? FittedBox(
                           fit: BoxFit.scaleDown,
                           alignment: AlignmentDirectional.centerStart,
                           child: Row(
                           crossAxisAlignment: CrossAxisAlignment.center,
                           children: [
                             if (p.bestSeller)
                               AdawyPill(
                                 label: str.bestSeller,
                                 color: accent,
                                 onColor: onAccent,
                               ),
                             if (p.bestSeller && p.isNew)
                               const SizedBox(width: AppSpacing.xs),
                             if (p.isNew)
                               AdawyPill(
                                 label: str.newItem,
                                 color: accent,
                                 bordered: true,
                               ),
                             if ((p.bestSeller || p.isNew) &&
                                 p.isWholesaleItem)
                               const SizedBox(width: AppSpacing.xs),
                             if (p.isWholesaleItem)
                               AdawyPill(
                                 label: str.wholesaleItem,
                                 color: accent,
                                 bordered: true,
                               ),
                           ],
                         ),
                       )
                       : null,
                 ),
                 const SizedBox(height: AppSpacing.sm),
                // CATALOG-UX round 2: the query highlights INSIDE the name
                // (normalized match, raw string preserved); plain Text when
                // there is no hit so tests/semantics keep the simple path.
                if (queryRange == null)
                  Text(
                    displayName,
                    style: tt.titleSmall,
                    // CARD-UX DEVICE FIX (owner screenshot: photos came out
                    // one-big-one-small): the photo inside Expanded+
                    // AspectRatio sizes from the cell's REMAINING height —
                    // a 2-line name stole height and shrank the photo.
                    // ONE name line everywhere = identical text-block
                    // height = identical photo size on every card (the
                    // full name lives on the detail page).
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                else
                  Text.rich(
                    TextSpan(
                      text: displayName.substring(0, queryRange.$1),
                      style: tt.titleSmall,
                      children: [
                        TextSpan(
                          text: displayName.substring(
                            queryRange.$1,
                            queryRange.$2,
                          ),
                          style: tt.titleSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        TextSpan(text: displayName.substring(queryRange.$2)),
                      ],
                    ),
                    // CARD-UX DEVICE FIX: one name line everywhere (same
                    // photo-size contract as the plain branch above).
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                // 2026-10-06: minimal floor gap so the name and code lines can
                // never paint on top of each other on devices with large
                // accessibility font scales, whatever the resolved leading is.
                const SizedBox(height: 2),
                // CARD-UX polish: the identity code gets a labeled form —
                // 'الكود 198' / 'Code 198' via the EXISTING pdfCode getter
                // (no new l10n; the # prefix alone read as debug noise).
                Text(
                  '${str.pdfCode} ${p.code}',
                  style: tt.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // CARD-UX polish: the money block re-leveled —
                          // the tier price is the PROMINENT first line,
                          // the wholesale hint below is ONE quiet gray
                          // line (no pill: a pill + text Wrap in a ~140px
                          // cell wrapped chaotically  the simple labeled
                          // line reads cleaner and can never zig-zag).
                          Text(
                            priceLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.titleMedium?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          // CARD-UX: retail-mode B2B hint  ONE flat line:
                          // 'الجملة: ٥,٧٥ ج.م'. maxLines 1 + ellipsis
                          // (AHEM-safe; the number is the payload  it
                          // never gets cut without the user seeing the
                          // full value on the detail page).
                          if (!widget.wholesaleTier && p.isWholesaleItem)
                            Text(
                              str.wholesalePriceHint(
                                '${formatMoney(p.wholesalePrice!)} ${str.egp}',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          // CATALOG-UX round 2: wholesale mode speaks in
                          // SAVINGS  the tier fold as a rounded percent,
                          // hidden below 1% (fóil 60/60 shows nothing).
                          if (widget.wholesaleTier &&
                              p.isWholesaleItem &&
                              p.savingsPercent >= 1)
                            Text(
                              str.savePercent(p.savingsPercent),
                              style: tt.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (widget.onAdd != null)
                      IconButton(
                        tooltip: str.addToQuote,
                        // R3 a11y: the compact density shrank the tap target
                        // below 48dp  the full-size button keeps the same
                        // icon at a finger-sized hit box.
                        // CARD-UX: the tap is CONFIRMED  + flips to a check
                        // for ~0.9s (reverts above) so a silent tap never
                        // reads as "did it work?".
                        // R4-MOTION (house voice): the default AnimatedSwitcher
                        // transition is linear-fade-only  every surface was
                        // moving to its own rhythm. Same cadence as the nav
                        // capsule: fade + 0.9→1 scale, easeOutCubic, 180ms.
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.9, end: 1).animate(
                                CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOutCubic,
                                ),
                              ),
                              child: child,
                            ),
                          ),
                          child: Icon(
                            _added
                                ? Icons.check_circle_rounded
                                : Icons.add_circle_rounded,
                            key: ValueKey(_added),
                            color: accent,
                          ),
                        ),
                        onPressed: _handleAdd,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── SHOP-W4B1: website-identity branch (SHOP_IDENTITY=true only) ─────────
  //
  // Mirror of the handoff ProductCard (aladawy-shop-flutter-handoff
  // aladawy_components.dart:197-293 + README §8) on the ShopSurface tokens:
  // square photo on surfaceRaised (BoxFit.cover), tags top-start (bestseller
  // = solid ink block, others translucent + hairline), save button top-end
  // 32×32, body padding 16, name (cardName 15/600) + bare mono code, price
  // row = W2 formatMoney (LATIN digits  routes the card through the W4a
  // digits verdict) + 'ج.م/EGP / unit' micro label, hairline cell borders
  // (end+bottom per cell; the grid start rule rides [ProductCard
  // .identityStartRule]  §7.2 "the grid itself draws a start and bottom
  // border", carried by the start-most column so interior lines never
  // double).
  //
  // Shop-only behaviors the handoff card lacks are PRESERVED (restyle, not
  // redesign): Hero photo flight (image-only, R3), add-to-quote button
  // (feedback + haptics + motion unchanged), wholesale hint + savings lines
  // (test-pinned), one semantics label. DEVIATION: the handoff puts the
  // WHOLESALE tag at the price-row end  the shop add button shares that
  // row, so the tag rides the photo tags row to keep the price legible in a
  // ~170px cell (same handoff tag style). Reduced motion: this pass changes
  // no motion (W4b contract). Text scale stays clamped (withNoTextScaling —
  // fixed-aspect cells cannot absorb scaled line stacks, same contract as
  // the flag-off card).
  //
  // File-length note: this branch pushes the file past the 500-line cap —
  // extraction needs a new file outside this session's ownership; disclosed
  // to the PM instead of self-granting.
  Widget _buildIdentity(BuildContext context) {
    final p = widget.product;
    final str = context.str;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    final name = str.productName(p.nameAr, p.nameEn);
    final priceLine =
        '${formatMoney(widget.strategy.price(p))} / ${str.unitLabel(p.unit)}';

    Widget chip(String text, {bool strong = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: strong ? c.ink : c.surface.withAlpha(204),
            border: strong ? null : Border.all(color: c.line),
          ),
          child: Text(
            isAr ? text : text.toUpperCase(),
            style: TextStyle(
              fontFamily: ShopFonts.mono,
              fontFamilyFallback: const [ShopFonts.bodyArabic],
              fontSize: 10,
              height: 1.5,
              letterSpacing: isAr ? 0 : 0.5,
              color: strong ? c.surface : c.inkMuted,
            ),
          ),
        );

    return Semantics(
      container: true,
      label: str.productSemanticLabel(name, priceLine),
      child: Container(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: widget.identityStartRule
                ? BorderSide(color: c.line)
                : BorderSide.none,
            end: BorderSide(color: c.line),
            bottom: BorderSide(color: c.line),
          ),
        ),
        child: Material(
          color: c.surface,
          child: InkWell(
            onTap: widget.onTap,
            child: MediaQuery.withNoTextScaling(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Square photo (handoff anatomy) in today's proven
                  // overflow-safe slot: Expanded + Align + AspectRatio  a
                  // tight cell shrinks the square instead of overflowing.
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Hero(
                              tag: ProductCard.heroTag(p.code),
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
                            PositionedDirectional(
                              top: 12,
                              start: 12,
                              end: 12,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        if (p.bestSeller)
                                          chip(str.bestSeller, strong: true),
                                        if (p.isNew) chip(str.newItem),
                                        if (p.isWholesaleItem)
                                          chip(str.wholesaleItem),
                                      ],
                                    ),
                                  ),
                                  // FIX-WAVE B-2: the heart is a labeled
                                  // save toggle  tooltip + semantics on
                                  // the plain 'Save' getter (no new key).
                                  Semantics(
                                    button: true,
                                    label: str.passkeyRenameSave,
                                    child: Tooltip(
                                      message: str.passkeyRenameSave,
                                      child: GestureDetector(
                                        onTap: () =>
                                            setState(() => _saved = !_saved),
                                        child: Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: c.surface.withAlpha(217),
                                            border: Border.all(color: c.line),
                                          ),
                                          child: Icon(
                                            _saved
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            size: 16,
                                            color: _saved
                                                ? c.ink
                                                : c.inkMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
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
                                maxLines: 2,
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
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.end,
                                    children: [
                                      Text(
                                        formatMoney(widget.strategy.price(p)),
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
                                  if (!widget.wholesaleTier &&
                                      p.isWholesaleItem)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        str.wholesalePriceHint(
                                          '${formatMoney(p.wholesalePrice!)} ${str.egp}',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: bodyFamily,
                                          fontSize: 11,
                                          height: 1.5,
                                          color: c.inkMuted,
                                        ),
                                      ),
                                    ),
                                  if (widget.wholesaleTier &&
                                      p.isWholesaleItem &&
                                      p.savingsPercent >= 1)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        str.savePercent(p.savingsPercent),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: bodyFamily,
                                          fontSize: 11,
                                          height: 1.5,
                                          color: c.signal,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (widget.onAdd != null)
                              IconButton(
                                tooltip: str.addToQuote,
                                icon: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeOutCubic,
                                  transitionBuilder: (child, animation) =>
                                      FadeTransition(
                                        opacity: animation,
                                        child: ScaleTransition(
                                          scale:
                                              Tween<double>(
                                                begin: 0.9,
                                                end: 1,
                                              ).animate(
                                                CurvedAnimation(
                                                  parent: animation,
                                                  curve: Curves.easeOutCubic,
                                                ),
                                              ),
                                          child: child,
                                        ),
                                      ),
                                  child: Icon(
                                    _added
                                        ? Icons.check_circle_rounded
                                        : Icons.add_circle_rounded,
                                    key: ValueKey(_added),
                                    color: c.signal,
                                  ),
                                ),
                                onPressed: _handleAdd,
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
