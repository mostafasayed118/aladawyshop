import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Vector logo/icon with a [Theme] tint default — no hardcoded colors.
///
/// [tint] null falls back to `colorScheme.primary`. Raw multicolor SVGs that
/// must keep their own palette should use `SvgPicture` directly, not this.
class AdawySvgIcon extends StatelessWidget {
  final String assetName;
  final double size;
  final Color? tint;
  final BoxFit fit;
  const AdawySvgIcon({
    super.key,
    required this.assetName,
    this.size = 24,
    this.tint,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.primary;
    return SvgPicture.asset(
      assetName,
      width: size,
      height: size,
      fit: fit,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
