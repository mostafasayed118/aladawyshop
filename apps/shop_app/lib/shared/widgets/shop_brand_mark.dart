import 'package:flutter/material.dart';

/// The shop's bundled brand mark (SHOP-BRAND): white mark on dark surfaces,
/// red on light  the same asset pair the splash and login gate use. Replaces
/// the kit's drawn [AdawyLogo] letter tile everywhere in the shop scope.
/// Caller-chosen surface variant: [auto] keeps today's ambient-brightness
/// branch (byte-identical pixels); [onDark]/[onLight] pin the asset pair.
enum ShopBrandMarkVariant { auto, onDark, onLight }

class ShopBrandMark extends StatelessWidget {
  final double size;
  final ShopBrandMarkVariant variant;
  const ShopBrandMark({
    super.key,
    this.size = 30,
    this.variant = ShopBrandMarkVariant.auto,
  });

  @override
  Widget build(BuildContext context) {
    final dark = switch (variant) {
      ShopBrandMarkVariant.onDark => true,
      ShopBrandMarkVariant.onLight => false,
      ShopBrandMarkVariant.auto =>
        Theme.of(context).brightness == Brightness.dark,
    };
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
