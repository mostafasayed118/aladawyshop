import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/notifications/presentation/widgets/notifications_bell.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quantity_rules.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';
import 'package:shop_app/shared/widgets/shop_price_text.dart';

/// NAV N3 branch 1: the minimal cart tab  the bag lines + qty steppers +
/// the tier total, with ONE CTA into the existing quote flow (/home/quote)
/// where coupon/delivery/customer/send live (minimal-path choice: no quote
/// logic is duplicated here). Reads [CartCubit] for the bag and
/// [CatalogCubit] for the tier  single sources, no new state.
class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.shopNavCart,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        // NOTIF N-UI: the shared bell (cubit provided above the router).
        actions: const [NotificationsBell()],
      ),
      body: BlocBuilder<CartCubit, CartState>(
        builder: (context, cart) {
          if (cart.lines.isEmpty) {
            return AdawyEmptyState(
              icon: Icons.shopping_bag_outlined,
              title: str.quoteEmpty,
              actionLabel: str.shopNavStore,
              onAction: () => context.go('/home'),
            );
          }
          // The tier follows the catalog switch (single source).
          final wholesale = context.select<CatalogCubit, bool>(
            (c) => c.state.wholesale,
          );
          final strategy = wholesale ? WholesaleStrategy() : RetailStrategy();
          return AdawyContentWidth(
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: cart.lines.length,
                    itemBuilder: (_, i) =>
                        _CartRow(line: cart.lines[i], strategy: strategy),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              str.total,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            ShopPriceText(
                              amount: cart.total(strategy),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => context.push('/home/quote'),
                            child: Text(str.quoteSend),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CartRow extends StatelessWidget {
  final CartLine line;
  final PriceStrategy strategy;

  const _CartRow({required this.line, required this.strategy});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final cubit = context.read<CartCubit>();
    final p = line.product;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  str.productName(p.nameAr, p.nameEn),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                Text(
                  '#${p.code} • ${formatMoney(line.total(strategy))} ${str.egp}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: str.qtyDecrease,
            icon: const Icon(Icons.remove_circle_outline_rounded),
            // QA-2 T-QTY: the minus is disabled AT the floor and jumps by
            // the row's multiple — it can never land off-multiple or below
            // minQty (the shared quantity-rules math).
            onPressed: canDecrementQty(line.qty, minQty: p.minQty)
                ? () => cubit.setQty(
                    p.code,
                    steppedDownQty(
                      line.qty,
                      minQty: p.minQty,
                      qtyMultiple: p.qtyMultiple,
                    ),
                  )
                : null,
          ),
          Text('${line.qty}', style: Theme.of(context).textTheme.titleMedium),
          IconButton(
            tooltip: str.qtyIncrease,
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => cubit.setQty(
              p.code,
              steppedUpQty(
                line.qty,
                minQty: p.minQty,
                qtyMultiple: p.qtyMultiple,
              ),
            ),
          ),
          IconButton(
            tooltip: str.remove,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => cubit.remove(p.code),
          ),
        ],
      ),
    );
  }
}
