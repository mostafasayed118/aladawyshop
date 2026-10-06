import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';

/// NAV N3: the shop bottom-nav shell — [AdawyBottomNav] over the
/// [StatefulNavigationShell] (IndexedStack, tab state kept). Mirrors
/// pack_app's `_PackShell`.
///
/// The cart destination carries a LIVE badge: a [BlocBuilder] on
/// [CartCubit] feeds the distinct line count (`state.lines.length`) —
/// null when the bag is empty, so the badge never renders as 0.
class ShopShell extends StatelessWidget {
  final StatefulNavigationShell shell;

  const ShopShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) {
        final lineCount = cart.lines.length;
        return Scaffold(
          body: shell,
          bottomNavigationBar: AdawyBottomNav(
            currentIndex: shell.currentIndex,
            onTap: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              AdawyNavDestination(
                icon: Icons.storefront_outlined,
                selectedIcon: Icons.storefront_rounded,
                label: str.shopNavStore,
              ),
              AdawyNavDestination(
                icon: Icons.shopping_bag_outlined,
                selectedIcon: Icons.shopping_bag_rounded,
                label: str.shopNavCart,
                badge: lineCount > 0 ? lineCount : null,
              ),
              AdawyNavDestination(
                icon: Icons.receipt_long_outlined,
                selectedIcon: Icons.receipt_long_rounded,
                label: str.shopNavInvoices,
              ),
              AdawyNavDestination(
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
                label: str.shopNavAccount,
              ),
            ],
          ),
        );
      },
    );
  }
}
