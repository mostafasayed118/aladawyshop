import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import 'glass_card.dart';

/// The two-tier price cards (W3 U-2): retail + wholesale side by side, one
/// GlassCard per tier — label (labelMedium, onSurfaceVariant) above the
/// value (titleLarge, forced LTR for the number+currency run). Tier labels
/// and the currency word come from l10n (`context.str`); [format] formats
/// the NUMBER only — pass `formatEgp` from adawy_core (integral-aware),
/// keeping this widget free of a core dependency.
class PriceTiersCard extends StatelessWidget {
  final num retail;
  final num wholesale;
  final String Function(num) format;

  const PriceTiersCard({
    super.key,
    required this.retail,
    required this.wholesale,
    required this.format,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  str.retail,
                  style: tt.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${format(retail)} ${str.egp}',
                  style: tt.titleLarge,
                  textDirection: TextDirection.ltr,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  str.wholesale,
                  style: tt.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${format(wholesale)} ${str.egp}',
                  style: tt.titleLarge,
                  textDirection: TextDirection.ltr,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
