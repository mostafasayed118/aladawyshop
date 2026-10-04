import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../src/haptics/adawy_haptics.dart';
import '../theme/app_tokens.dart';

/// One selectable delivery option (CORE-SERVER batch): the slot value as
/// the headline, the optional address spelled out under its own
/// `str.deliveryAddress` label, and a radio-style selection marker.
///
/// Strings come from `context.str` only (HARD RULE 1); colors from
/// `colorScheme` only (HARD RULE 2 — `secondaryContainer`/`primary` for
/// the selected state, `surface`/`outlineVariant` otherwise, text via
/// `onSurface`/`onSurfaceVariant`/`onSecondaryContainer`). The [slot] and
/// [address] TEXTS are caller-owned localized copy — the tile renders,
/// never authors, them.
class DeliverySlotTile extends StatelessWidget {
  /// The slot text shown as the headline (e.g. "صباحا — ٩ إلى ١٢").
  final String slot;

  /// Optional delivery address rendered under the [str.deliveryAddress]
  /// label; omit for a slot-only picker row.
  final String? address;

  final bool selected;

  /// Fired with [slot] on tap — the caller owns selection state.
  final ValueChanged<String> onSelected;

  const DeliverySlotTile({
    super.key,
    required this.slot,
    required this.onSelected,
    this.address,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final str = context.str;

    return Material(
      color: selected ? scheme.secondaryContainer : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          AdawyHaptics.selection();
          onSelected(slot);
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.deliverySlot,
                      style: tt.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      slot,
                      style: tt.titleMedium?.copyWith(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
                      ),
                    ),
                    if (address != null && address!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        str.deliveryAddress,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        address!,
                        style: tt.bodyMedium?.copyWith(
                          color: selected
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
