import 'dart:convert';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/shared/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';
import 'package:shop_app/shared/widgets/shop_price_text.dart';

part '../widgets/product_detail_widgets.dart';
part '../widgets/product_detail_cards.dart';

/// SHOP-W4B2 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// Product detail  reached by `push` from the catalog card, so Back returns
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
  // CQ-03: future hoisted out of build  rebuilding (theme toggle, cart
  // badge, locale) must not re-fire it; not final: retry re-fires it.
  // TASK 34-P5: the row resolves through the shell-scoped CatalogCubit —
  // the page no longer reaches into the service locator directly.
  late final _cubit = context.read<CatalogCubit>();
  late Future<Product?> _product = _cubit.byCode(widget.code);

  // CATALOG-UX round 2: the same-category row resolves once, same pattern.
  // FIX-WAVE P-3: chains off [_product]  the resolved row is REUSED, one
  // byCode DB hit per detail open (the old call re-ran byCode inside the
  // cubit). Unknown code  the empty shelf, same as before.
  late final Future<List<Product>> _related = _product.then(
    (p) => p == null ? const <Product>[] : _cubit.related(p),
  );

  /// CATALOG-UX round 2: chosen quantity  null until the user touches the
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
          // block + title + price card) instead of a bare spinner  same
          // recipe as the catalog grid skeleton.
          return _DetailSkeleton(title: str.shopTitle);
        }
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(str.commonErrorTitle),
                const SizedBox(height: AppSpacing.md),
                FilledButton.tonal(
                  onPressed: () =>
                      setState(() => _product = _cubit.byCode(widget.code)),
                  child: Text(str.commonRetry),
                ),
              ],
            ),
          );
        }
        final p = snap.data;
        if (p == null) {
          // TASK 34-S16: unknown store code  see [_DetailNotFound].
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
            // E4-PERLINE: the picked tier LIVES in the global cubit (the
            // boxes above drive it) — the add stamps that same tier
            // CONCRETELY on the line (B3, the frozen detail-tier contract).
            final wholesale = context.read<CatalogCubit>().state.wholesale;
            context.read<CartCubit>().addQty(
              p,
              qty,
              tier: wholesale ? QuoteTier.wholesale : QuoteTier.retail,
            );
            context.push('/home/quote');
          },
          onOpenViewer: () => _openViewer(context, p),
          onShare: () => _shareProduct(context, p),
        );
      },
    );
  }

  /// CATALOG-UX round 2: OS share sheet with the item as text. The catch is
  /// deliberate  no share target (desktop tests, plugin-less env) keeps the
  /// button a silent no-op instead of crashing the page.
  Future<void> _shareProduct(BuildContext context, Product p) async {
    final str = context.str;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: str.productShareText(
            str.productName(p.nameAr, p.nameEn),
            '#${p.code}',
            '${formatMoney(p.retailPrice)} ${str.egp}',
          ),
        ),
      );
    } catch (_) {
      // TOAST wave (2026-11-08): the old behaviour was a silent no-op, which
      // reads as "the button is broken" on a device with no share target.
      if (!context.mounted) return;
      showAppToast(context, str.productShareFailed, tone: AppToastTone.error);
    }
  }

  /// CATALOG-UX round 6: fullscreen photo viewer  contain-fit on the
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
// handoff components are MIRRORED, never imported): bordered square image →
// title + mono meta → muted 16 summary → price (shared _identityPriceWrap)
// + cheaper lines → tier selector (choice) / one-price box → option chips →
// rule → live TOTAL → code spec row → today's related shelf; stepper + MOQ
// hint + add/save CTAs live in the PINNED bar. Test pins (flag-ON runs):
// ONE Hero, circle-outline stepper icons, ONE qty text, CTA hittable while
// scrolled to the shelf, each flag-off string once INSIDE the first paint
// range (below-fold lazy children are finder-offstage). MISSING LABELS
// (frozen l10n  skipped, never hardcoded): the one-price box sentence, the
// TOTAL note, the retail tier description, an options heading, the
// Category/Unit/Min-order spec labels.

/// W3-DATA options_json (canonical [{key, ar, en}] TEXT) → display pairs
/// for the identity chips. Type-guards, never hard casts: any malformed
/// payload → null (chips skipped; the page keeps working).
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

/// §8 option chips (options_json data): bordered, 16×12 touch padding,
/// 14 px muted; selected = solid red/white. PAGE-LOCAL selection only.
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
                style: _identityText(
                  context,
                  c,
                  14,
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

/// The identity product page  the tier selection drives the GLOBAL
/// CatalogCubit tier (E-4 opt 1; owner-accepted side effects: the shelf
/// reprices + the choice persists per device); the option stays page-local.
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
  /// Option key stays page-local  the tier moved to the GLOBAL cubit.
  String? _option;

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final p = widget.p;
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final mq = MediaQuery.sizeOf(context);
    final type = ShopType(isArabic: isAr, screenWidth: mq.width);
    final shape = pricingShape(p.retailPrice, p.wholesalePrice);
    // E-4 opt 1: the tier boxes below DRIVE the global cubit tier.
    final wholesale = context.select<CatalogCubit, bool>(
      (c) => c.state.wholesale,
    );
    // The live unit price follows the selected (now global) tier.
    final unitPrice = wholesale && shape == PricingShape.choice
        ? (p.wholesalePrice ?? p.retailPrice)
        : p.retailPrice;
    final options = _identityOptions(p.optionsJson, isAr);
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.productName(p.nameAr, p.nameEn),
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        actions: [
          IconButton(
            tooltip: str.productShare,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: widget.onShare,
          ),
        ],
      ),
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(ShopSpace.gutter(mq.width)),
          child: ResponsiveTwoPane(
            firstFlex: 5,
            secondFlex: 7,
            gap: 24,
            // Mobile: header stacked (image -> title -> meta -> desc ->
            // price). Tablet/desktop: image left, purchase column right
            // (mirrors pack_app product detail, RESPONSIVE_STANDARD.md).
            first: _headerImage(context, c),
            second: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _headerText(context, c, type, isAr, unitPrice),
                const SizedBox(height: 16),
                // §8 PRICE step: tier selector only on a real fold; else the box.
                if (shape == PricingShape.choice) ...[
                  _IdentityTierBox(
                    p: p,
                    selected: !wholesale,
                    onTap: () =>
                        context.read<CatalogCubit>().toggleWholesale(false),
                  ),
                  const SizedBox(height: 8),
                  _IdentityTierBox(
                    p: p,
                    wholesaleBox: true,
                    selected: wholesale,
                    onTap: () =>
                        context.read<CatalogCubit>().toggleWholesale(true),
                  ),
                ] else
                  _IdentityTierBox(p: p),
                if (options != null) ...[
                  const SizedBox(height: 16),
                  _IdentityOptionChips(
                    options: options,
                    selected: _option,
                    onSelected: (k) => setState(() => _option = k),
                  ),
                ],
                const SizedBox(height: 16),
                _identityTotalSpec(context, p, unitPrice, widget.qty),
                const SizedBox(height: 24),
                // "Also in category"  logic + cells untouched (identity cells
                // would add per-cell Heroes → breaks the one-hero pin).
                _RelatedShelf(related: widget.related, accent: c.signal),
              ],
            ),
          ),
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

  /// §8 image pane (first pane of the adaptive layout): bordered square
  /// image with the pinned Hero + viewer gesture.
  Widget _headerImage(BuildContext context, ShopSurfaceColors c) {
    final p = widget.p;
    return ConstrainedBox(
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
                child: ColoredBox(
                  color: c.surfaceRaised,
                  child: AdawyProductImage(
                    imageUrl: p.imagePath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// §8 text pane (second pane): title, the EXACT flag-off meta line,
  /// muted summary, then the mono price + "EGP / unit" micro.
  Widget _headerText(
    BuildContext context,
    ShopSurfaceColors c,
    ShopType type,
    bool isAr,
    num unitPrice,
  ) {
    final str = context.str;
    final p = widget.p;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    final cheapLine = TextStyle(
      fontFamily: bodyFamily,
      fontSize: 13,
      height: 1.625,
      fontWeight: FontWeight.w600,
      color: c.signal,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          str.productName(p.nameAr, p.nameEn),
          style: type.title.copyWith(color: c.ink),
        ),
        const SizedBox(height: 4),
        Text(
          '#${p.code} \u2022 ${str.categoryLabel(p.category)} \u2022 '
          '${str.unitLabel(p.unit)}',
          style: type.code.copyWith(color: c.inkFaint),
        ),
        if ((p.description ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p.description!, style: type.body.copyWith(color: c.inkMuted)),
        ],
        const SizedBox(height: 12),
        _identityPriceWrap(
          context,
          unitPrice,
          str.unitLabel(p.unit),
          str.egp,
          size: 20,
        ),
        // Test-pinned cheaper lines: stay INSIDE the first paint range.
        if (p.isWholesaleItem) ...[
          const SizedBox(height: 4),
          Text(str.wholesaleCheaper, style: cheapLine),
          if (p.savingsPercent >= 1)
            Text(str.savePercent(p.savingsPercent), style: cheapLine),
        ],
      ],
    );
  }
}

/// §8 tail: the live TOTAL row (top rule, mono 30 = unit price × qty at
/// the tier) + the code spec row (bottom rule; only the code label has a
/// frozen getter  Category/Unit/Min-order labels = MISSING LABELS). The
/// TOTAL note = MISSING LABEL  skipped.
Widget _identityTotalSpec(BuildContext context, Product p, num price, int qty) {
  final str = context.str;
  final c = ShopSurface.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _identityRow(
        context,
        label: str.total,
        labelStyle: _identityText(context, c, 14, weight: FontWeight.w600),
        value: _identityPriceWrap(
          context,
          price * qty,
          str.unitLabel(p.unit),
          str.egp,
          size: 30,
        ),
        topRule: true,
      ),
      _identityRow(
        context,
        label: str.pdfCode,
        labelStyle: _identityText(context, c, 13, color: c.inkMuted),
        value: Text(p.code, style: _identityText(context, c, 13, mono: true)),
      ),
    ],
  );
}
