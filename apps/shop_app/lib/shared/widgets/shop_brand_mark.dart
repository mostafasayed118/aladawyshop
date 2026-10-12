import 'package:flutter/material.dart';

/// The shop's bundled brand mark (SHOP-BRAND): white mark on dark surfaces,
/// red on light  the same asset pair the splash and login gate use. Replaces
/// the kit's drawn [AdawyLogo] letter tile everywhere in the shop scope.
class ShopBrandMark extends StatelessWidget {
  final double size;
  const ShopBrandMark({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      dark
          ? 'assets/brand/logo-mark-white.png'
          : 'assets/brand/logo-mark-red.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.storefront_rounded,
        size: size,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}
