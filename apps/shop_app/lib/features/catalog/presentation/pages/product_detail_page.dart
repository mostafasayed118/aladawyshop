import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/shared/domain/pricing.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';

/// Product detail — reached by `push` from the catalog card, so Back returns
/// to the grid (HARD RULES). Loads its row by store [code]; both tiers shown.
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

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return FutureBuilder(
      future: _product,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AdawyAppBar(title: str.shopTitle),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final p = snap.data;
        if (p == null) {
          // TASK 34-S16: unknown store code — the old body rendered only the
          // raw code string: not localized, no way back. The CTA pops to the
          // catalog the page was pushed from; go('/home') covers the
          // deep-link case where the stack is empty.
          return Scaffold(
            appBar: AdawyAppBar(title: str.shopTitle),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 56,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    str.shopNotFound,
                    style: tt.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '#${widget.code}',
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                    child: Text(str.back),
                  ),
                ],
              ),
            ),
          );
        }
        final accent = Theme.of(context).brightness == Brightness.dark
            ? scheme.primary
            : scheme.secondary;
        final tint = ProductCard.tintFor(p.category, scheme);
        final cheaper = p.isWholesaleItem;
        return Scaffold(
          appBar: AdawyAppBar(title: str.productName(p.nameAr, p.nameEn)),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              GlassCard(
                highlight: true,
                child: Column(
                  children: [
                    Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: tint,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: AdawyProductImage(
                        imageUrl: p.imagePath,
                        fit: BoxFit.cover,
                        // Bundled real shelf imagery (D1); gradient icon stays
                        // as the offline fallback if a path is ever missing.
                        errorWidget: (_, _, _) => Icon(
                          // SHOP-CLIENT micro-fix: token, not Colors.white
                          // (hard rule 2) — the gradient is scheme roles.
                          Icons.inventory_2_rounded,
                          color: scheme.onPrimary,
                          size: 40,
                        ),
                      ),
                    ).animate().scale(
                      duration: 450.ms,
                      curve: Curves.easeOutBack,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      str.productName(p.nameAr, p.nameEn),
                      style: tt.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      '#${p.code} • ${str.categoryLabel(p.category)} • ${str.unitLabel(p.unit)}',
                      style: tt.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (p.bestSeller || p.isNew || p.isWholesaleItem) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        alignment: WrapAlignment.center,
                        children: [
                          if (p.bestSeller)
                            Text(
                              str.bestSeller,
                              style: tt.labelMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          if (p.isNew)
                            Text(
                              str.newItem,
                              style: tt.labelMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          if (p.isWholesaleItem)
                            Text(
                              str.wholesaleItem,
                              style: tt.labelMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ).animate().fadeIn().slideY(begin: 0.06, end: 0),
              const SizedBox(height: AppSpacing.md),
              GlassCard(
                child: Column(
                  children: [
                    _priceRow(
                      context,
                      str.retail,
                      p.retailPrice,
                      str.egp,
                      false,
                      accent,
                    ),
                    const Divider(),
                    _priceRow(
                      context,
                      str.wholesale,
                      p.wholesalePrice ?? p.retailPrice,
                      str.egp,
                      cheaper,
                      accent,
                    ),
                    if (cheaper) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        str.wholesaleCheaper,
                        style: tt.labelMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text(str.addToQuote),
                  onPressed: () {
                    context.read<CartCubit>().add(p);
                    context.push('/home/quote');
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _priceRow(
    BuildContext context,
    String label,
    double value,
    String currency,
    bool active,
    Color accent,
  ) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Text(label, style: tt.titleSmall),
        const Spacer(),
        Text(
          '${formatEgp(value)} $currency',
          style: tt.titleMedium?.copyWith(
            color: active ? accent : scheme.onSurface,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
