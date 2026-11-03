import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

/// SHOP-W4B6 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// NAV N3: the shop bottom-nav shell  [AdawyBottomNav] over the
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
    // REBUILD SCOPING (2026-10-14): the Scaffold is built ONCE and the cart
    // BlocBuilder lives INSIDE bottomNavigationBar  a cart emit rebuilds
    // only the bar subtree (the line count is the bar's only cart input).
    return Scaffold(
      // IMP-5a: the shell's branch signal rides ABOVE the kept-alive branch
      // container so hidden-branch descendants (marquee drivers) can idle.
      // The index is the same shell.currentIndex the nav bar reads; the
      // shell rebuilds on every branch switch (the route's builder hands
      // over a fresh shell), so the scope value follows for free.
      body: ActiveBranchScope(
        activeBranchIndex: shell.currentIndex,
        child: shell,
      ),
      bottomNavigationBar: BlocBuilder<CartCubit, CartState>(
        builder: (context, cart) {
          final lineCount = cart.lines.length;
          // One destination list serves both bars (same icons/labels/badge —
          // hoisting changes no widget under either flag).
          final destinations = [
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
          ];
          return shopIdentity
              // SHOP-W4B6: the §8 app bottom-nav note  black field surface
              // with the same icons and red badges (handoff README §8).
              ? _IdentityShellBar(
                  currentIndex: shell.currentIndex,
                  onTap: (i) => shell.goBranch(
                    i,
                    initialLocation: i == shell.currentIndex,
                  ),
                  destinations: destinations,
                )
              : AdawyBottomNav(
                  currentIndex: shell.currentIndex,
                  onTap: (i) => shell.goBranch(
                    i,
                    initialLocation: i == shell.currentIndex,
                  ),
                  destinations: destinations,
                );
        },
      ),
    );
  }
}

// ── SHOP-W4B6: website-identity shell bar (SHOP_IDENTITY=true only) ────────
// The bar IS a field surface: wrapped in [ShopSurface.field] (self-contained
// black band  paints its background + ink slots, no app-level wrapper
// needed), so the same widget reads the right slots in production and in
// non-theme test harnesses alike.
//
// Anatomy (handoff §8 header / app bottom-nav note): 4 icon-only
// destinations fill the Row, 18 px glyphs (§5 header-icon size) on 44 px
// touch slots; inactive = outlined icon in `inkMuted`, active = filled
// icon in `ink` over a 1 px underline (the website active nav language).
// The bag badge speaks the §8 CountBadge language with red block, white
// mono 10, fully round, min 18×18, offset -18 px at the top-end corner
// (no heart destination exists in this shell, so the ink-tone heart badge
// has no carrier here).
//
// Navigation LOGIC untouched: the SAME [shell.goBranch] closure, the SAME
// selection haptic, the SAME Semantics/Tooltip labels per destination.
class _IdentityShellBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<AdawyNavDestination> destinations;

  const _IdentityShellBar({
    required this.currentIndex,
    required this.onTap,
    required this.destinations,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: ShopSurfaceColors.field.line,
            width: ShopSpace.hairline,
          ),
        ),
      ),
      child: ShopSurface.field(
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(child: _destination(context, destinations[i], i)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    AdawyNavDestination destination,
    int index,
  ) {
    final active = index == currentIndex;
    return Semantics(
      label: destination.label,
      button: true,
      selected: active,
      child: Tooltip(
        message: destination.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AdawyHaptics.selection();
            onTap(index);
          },
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _icon(context, destination, active),
                const SizedBox(height: 4),
                // The 1 px active underline (inactive = invisible spacer so
                // the row height never shifts).
                Container(
                  width: 24,
                  height: ShopSpace.hairline,
                  color: active
                      ? ShopSurface.of(context).ink
                      : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The destination icon with the §8 CountBadge overhang (red block, white
  /// mono 10, fully round, min 18×18, -18 px top-end offset clear of the icon).
  Widget _icon(
    BuildContext context,
    AdawyNavDestination destination,
    bool active,
  ) {
    final c = ShopSurface.of(context);
    final icon = Icon(
      active
          ? (destination.selectedIcon ?? destination.icon)
          : destination.icon,
      size: ShopSize.iconHeader,
      color: active ? c.ink : c.inkMuted,
    );
    final count = destination.badge;
    if (count == null || count <= 0) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        PositionedDirectional(
          top: -18,
          end: -18,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(
              minWidth: ShopSize.countBadge,
              minHeight: ShopSize.countBadge,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.signal,
              borderRadius: ShopRadius.pill,
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              style: TextStyle(
                fontFamily: ShopFonts.mono,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1,
                color: c.signalInk,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
