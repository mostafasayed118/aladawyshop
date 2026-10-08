import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';

part '../widgets/product_detail_widgets.dart';
part '../widgets/product_detail_cards.dart';

/// SHOP-W4B2 identity gate — per-file read of the SAME dart-define as
/// app.dart's `shopIdentity` (must mirror its defaultValue; a per-file const
/// avoids dragging the app/router import graph into every widget).
const bool _shopIdentity = bool.fromEnvironment(
  'SHOP_IDENTITY',
  defaultValue: false,
);

/// Product detail — reached by `push` from the catalog card, so Back returns
/// to the grid (HARD RULES). Loads its row by store [code]; both tiers shown.
///
/// SHOP-SLIM-2: decomposed into private widgets (skeleton / not-found / loaded
/// body / header card / price card / related shelf / bottom bar / price row).
/// State ownership stays here: [_qty] lives in the State, children receive
/// values + callbacks. Visual tree byte-identical.
class ProductDetailPage extends StatefulWidget {
  final String code;
  const ProductDetailPage({super.key, required this.code});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  // CQ-03: future hoisted out of build — rebuilding (theme toggle, cart
  // badge, locale) must not re-fire the query.
  // TASK 34-P5: the row resolves through the shell-scoped CatalogCubit —
  // the page no longer reaches into the service locator directly.
  late final _product = context.read<CatalogCubit>().byCode(widget.code);

  // CATALOG-UX round 2: the same-category row resolves once, same pattern.
  late final _related = context.read<CatalogCubit>().related(widget.code);

  /// CATALOG-UX round 2: chosen quantity — null until the user touches the
  /// stepper, so a fresh page always opens at the item's B2B floor.
  int? _qty;

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return FutureBuilder(
      future: _product,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          // CATALOG-UX round 4: a skeleton mirroring the real layout (photo
          // block + title + price card) instead of a bare spinner — same
          // recipe as the catalog grid skeleton.
          return _DetailSkeleton(title: str.shopTitle);
        }
        final p = snap.data;
        if (p == null) {
          // TASK 34-S16: unknown store code — see [_DetailNotFound].
          return _DetailNotFound(title: str.shopTitle, code: widget.code);
        }
        final scheme = Theme.of(context).colorScheme;
        final accent = Theme.of(context).brightness == Brightness.dark
            ? scheme.primary
            : scheme.secondary;
        final qty = _qty ?? p.minQty;
        return _DetailLoaded(
          p: p,
          accent: accent,
          cheaper: p.isWholesaleItem,
          qty: qty,
          related: _related,
          canDecrement: qty > p.minQty,
          onDecrement: () => setState(() {
            final dec = qty - p.qtyMultiple;
            _qty = dec < p.minQty ? p.minQty : dec;
          }),
          onIncrement: () => setState(() => _qty = qty + p.qtyMultiple),
          onAddToCart: () {
            // R3: eyes-free confirmation the item landed.
            AdawyHaptics.success();
            context.read<CartCubit>().addQty(p, qty);
            context.push('/home/quote');
          },
          onOpenViewer: () => _openViewer(context, p),
          onShare: () => _shareProduct(context, p),
        );
      },
    );
  }

  /// CATALOG-UX round 2: OS share sheet with the item as text. The catch is
  /// deliberate — no share target (desktop tests, plugin-less env) keeps the
  /// button a silent no-op instead of crashing the page.
  Future<void> _shareProduct(BuildContext context, Product p) async {
    final str = context.str;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: str.productShareText(
            str.productName(p.nameAr, p.nameEn),
            '#${p.code}',
            '${formatEgp(p.retailPrice)} ${str.egp}',
          ),
        ),
      );
    } catch (_) {
      // no share target available — fail silently
    }
  }

  /// CATALOG-UX round 6: fullscreen photo viewer — contain-fit on the
  /// scheme surface (hard rule 2), free pinch+pan up to 5x, X to leave.
  /// Pinch on a 300px square is fiddly; the real inspection happens here.
  void _openViewer(BuildContext context, Product p) {
    showDialog<void>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final str = context.str;
        return Dialog.fullscreen(
          backgroundColor: scheme.surface,
          child: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: InteractiveViewer(
                    panEnabled: true,
                    maxScale: 5,
                    child: AdawyProductImage(
                      imageUrl: p.imagePath,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: AppSpacing.sm,
                  end: AppSpacing.sm,
                  child: IconButton.filledTonal(
                    tooltip: str.productZoomClose,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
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

// ── SHOP-W4B2: website-identity product page (SHOP_IDENTITY=true only) ─────
//
// Mirror of the handoff README §8 anatomy on the ShopSurface tokens (the
// handoff PriceText/QuantityStepper/pricingShape are MIRRORED, never
// imported): bordered square image → title + mono meta → muted 16 summary →
// mono 20 price + unit micro + cheaper lines → tier selector (choice) /
// one-price box → option chips → (rule → live TOTAL → spec rows, commit 2)
// → today's related shelf; the stepper + MOQ hint + add CTA live in the
// PINNED bar (test pins: ONE Hero, circle-outline stepper icons, ONE qty
// text, CTA hittable while scrolled to the shelf; every flag-off string
// exactly once INSIDE the first paint range — below-fold lazy children are
// finder-offstage).
//
// MISSING LABELS (frozen l10n — skipped, never hardcoded): the one-price box
// sentence, the TOTAL note, the retail tier description, an options heading,
// and the Category/Unit/Min-order spec labels.

/// W3-DATA options_json (canonical [{key, ar, en}] TEXT) → display pairs for
/// the identity chips. Defensive type-guards, never hard casts: any
/// malformed payload → null (chips skipped; the page keeps working).
List<({String key, String label})>? _identityOptions(String? raw, bool isAr) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.isEmpty) return null;
    final out = <({String key, String label})>[];
    for (final entry in decoded) {
      if (entry is! Map) return null;
      final key = entry['key'];
      final label = isAr ? entry['ar'] : entry['en'];
      if (key is! String || key.isEmpty) return null;
      if (label is! String || label.isEmpty) return null;
      out.add((key: key, label: label));
    }
    return out;
  } catch (_) {
    return null;
  }
}

/// §8 option chips (colour/size/scent — W3-DATA options_json): bordered
/// boxes, 16×12 touch padding, 14 px muted label; selected = solid red with
/// white text. Selection is PAGE-LOCAL visual state (no cart/quote wiring —
/// later wave). An options heading would need a new getter (MISSING LABELS).
class _IdentityOptionChips extends StatelessWidget {
  final List<({String key, String label})> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  const _IdentityOptionChips({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          InkWell(
            onTap: () => onSelected(selected == o.key ? null : o.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: selected == o.key ? c.signal : c.surface,
                border: Border.all(
                  color: selected == o.key ? c.signal : c.line,
                ),
              ),
              child: Text(
                o.label,
                style: TextStyle(
                  fontFamily: bodyFamily,
                  fontSize: 14,
                  height: 1.43,
                  color: selected == o.key ? c.signalInk : c.inkMuted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The identity product page — owns the PAGE-LOCAL tier/option selections
/// (visual only; quote-line identity + cart wiring = later wave).
class _IdentityPage extends StatefulWidget {
  final Product p;
  final int qty;
  final Future<List<Product>> related;
  final bool canDecrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onAddToCart;
  final VoidCallback onOpenViewer;
  final VoidCallback onShare;

  const _IdentityPage({
    required this.p,
    required this.qty,
    required this.related,
    required this.canDecrement,
    required this.onDecrement,
    required this.onIncrement,
    required this.onAddToCart,
    required this.onOpenViewer,
    required this.onShare,
  });

  @override
  State<_IdentityPage> createState() => _IdentityPageState();
}

class _IdentityPageState extends State<_IdentityPage> {
  /// Tier (false = retail default) + option key — page-local, visual only.
  bool _wholesale = false;
  String? _option;

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final p = widget.p;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final type = ShopType(
      isArabic: isAr,
      screenWidth: MediaQuery.sizeOf(context).width,
    );
    final shape = pricingShape(p.retailPrice, p.wholesalePrice);
    // The live unit price follows the tier selection (retail default).
    final unitPrice = _wholesale && shape == PricingShape.choice
        ? (p.wholesalePrice ?? p.retailPrice)
        : p.retailPrice;
    final options = _identityOptions(p.optionsJson, isAr);
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.productName(p.nameAr, p.nameEn),
        actions: [
          IconButton(
            tooltip: str.productShare,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: widget.onShare,
          ),
        ],
      ),
      body: AdawyContentWidth(
        child: ListView(
          padding: EdgeInsets.all(
            ShopSpace.gutter(MediaQuery.sizeOf(context).width),
          ),
          children: [
            _header(context, c, type, isAr, unitPrice),
            const SizedBox(height: 16),
            // §8 PRICE step: the tier selector ONLY when the item really
            // has a fold; single/retailOnly → the one-price box.
            if (shape == PricingShape.choice) ...[
              _IdentityTierBox(
                p: p,
                selected: !_wholesale,
                onTap: () => setState(() => _wholesale = false),
              ),
              const SizedBox(height: 8),
              _IdentityTierBox(
                p: p,
                wholesaleBox: true,
                selected: _wholesale,
                onTap: () => setState(() => _wholesale = true),
              ),
            ] else
              _IdentityTierBox.single(p: p),
            if (options != null) ...[
              const SizedBox(height: 16),
              _IdentityOptionChips(
                options: options,
                selected: _option,
                onSelected: (k) => setState(() => _option = k),
              ),
            ],
            const SizedBox(height: 24),
            // "Also in category" — logic untouched; cells stay today's
            // (identity cells would add per-cell Heroes → breaks the
            // one-hero pin at flag-ON).
            _RelatedShelf(related: widget.related, accent: c.signal),
          ],
        ),
      ),
      bottomNavigationBar: _IdentityBottomBar(
        p: p,
        qty: widget.qty,
        canDecrement: widget.canDecrement,
        onDecrement: widget.onDecrement,
        onIncrement: widget.onIncrement,
        onAddToCart: widget.onAddToCart,
      ),
    );
  }

  /// §8 header: bordered square image (the flag-off gesture nesting stays —
  /// one Hero, image-only), title, the EXACT flag-off meta line, muted 16
  /// summary, then the mono 20 price + "EGP / unit" micro.
  Widget _header(
    BuildContext context,
    ShopSurfaceColors c,
    ShopType type,
    bool isAr,
    num unitPrice,
  ) {
    final str = context.str;
    final p = widget.p;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                padding: const EdgeInsets.all(1),
                decoration: BoxDecoration(border: Border.all(color: c.line)),
                child: GestureDetector(
                  onTap: widget.onOpenViewer,
                  child: InteractiveViewer(
                    panEnabled: false,
                    minScale: 1,
                    maxScale: 3,
                    child: Hero(
                      tag: ProductCard.heroTag(p.code),
                      child: ClipRRect(
                        borderRadius: BorderRadius.zero,
                        child: ColoredBox(
                          color: c.surfaceRaised,
                          child: AdawyProductImage(
                            imageUrl: p.imagePath,
                            fit: BoxFit.cover,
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
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          str.productName(p.nameAr, p.nameEn),
          style: type.title.copyWith(color: c.ink),
        ),
        const SizedBox(height: 4),
        Text(
          '#${p.code} • ${str.categoryLabel(p.category)} • '
          '${str.unitLabel(p.unit)}',
          style: type.code.copyWith(color: c.inkFaint),
        ),
        if ((p.description ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p.description!, style: type.body.copyWith(color: c.inkMuted)),
        ],
        const SizedBox(height: 12),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 6,
          children: [
            Text(
              formatMoney(unitPrice),
              style: type.priceProduct.copyWith(color: c.ink),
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
        // The flag-off cheaper lines (test-pinned) render under the price —
        // they must stay INSIDE the first paint range: finders treat
        // below-fold lazy children as offstage
        // (SliverMultiBoxAdaptorElement.debugVisitOnstageChildren).
        if (p.isWholesaleItem) ...[
          const SizedBox(height: 4),
          Text(
            str.wholesaleCheaper,
            style: TextStyle(
              fontFamily: bodyFamily,
              fontSize: 13,
              height: 1.625,
              fontWeight: FontWeight.w600,
              color: c.signal,
            ),
          ),
          if (p.savingsPercent >= 1)
            Text(
              str.savePercent(p.savingsPercent),
              style: TextStyle(
                fontFamily: bodyFamily,
                fontSize: 13,
                height: 1.625,
                fontWeight: FontWeight.w600,
                color: c.signal,
              ),
            ),
        ],
      ],
    );
  }
}
