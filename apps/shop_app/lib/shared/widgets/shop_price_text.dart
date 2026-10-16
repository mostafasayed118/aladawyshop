import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import 'package:shop_app/shared/data/pricing.dart';

/// KIT-P1 W9: the one money-label presentation for shop —
/// `'${formatMoney(amount)} ${context.str.egp}'` with the central
/// [formatMoney] (LATIN digits via W2; no formatting change, single-space
/// join, currency AFTER the number per §11).
///
/// Variant shapes keep their call-site interpolation: prefixed forms
/// (`'-… ج.م'`, `'+… ج.م'`, `'#CODE • … ج.م'`, `'{label}: … ج.م'`),
/// unit-suffixed forms (`'… ج.م / وحدة'`, `'ج.م / …'`), string-builder
/// arguments ([str.wholesalePriceHint], share text, notification joins)
/// and split price+currency rows.
class ShopPriceText extends StatelessWidget {
  final num amount;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const ShopPriceText({
    super.key,
    required this.amount,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      '${formatMoney(amount)} ${context.str.egp}',
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
