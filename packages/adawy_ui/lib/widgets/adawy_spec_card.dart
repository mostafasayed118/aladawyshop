import 'package:flutter/material.dart';

import 'glass_card.dart';

/// The product spec-rows card (W4 S-1): one GlassCard of label/value rows
/// with hairline dividers between entries (none after the last). Labels and
/// values arrive already localized; the value run is forced LTR for
/// numbers/codes.
class AdawySpecCard extends StatelessWidget {
  final Map<String, String> specs;

  const AdawySpecCard({super.key, required this.specs});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final entry in specs.entries)
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: tt.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          entry.value,
                          style: tt.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                        ),
                      ),
                    ],
                  ),
                ),
                if (entry.key != specs.keys.last)
                  Divider(height: 1, indent: 16, color: scheme.outlineVariant),
              ],
            ),
        ],
      ),
    );
  }
}
