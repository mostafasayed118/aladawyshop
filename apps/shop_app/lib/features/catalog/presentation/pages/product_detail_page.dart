import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/domain/pricing.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';

part '../widgets/product_detail_widgets.dart';
part '../widgets/product_detail_cards.dart';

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
