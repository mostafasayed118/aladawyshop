part of '../pages/catalog_page.dart';

/// Instant retail/wholesale tier selector — the tier source for the whole app
/// (quote page chips + totals follow it).
///
/// Segmented two-half control (retail | wholesale). Same public contract as
/// the old Switch (wholesale + onToggle(bool)) so the cubit wiring is
/// untouched — only the pixels changed.
class _TierSwitchCard extends StatelessWidget {
  final bool wholesale;
  final ValueChanged<bool> onToggle;

  const _TierSwitchCard({required this.wholesale, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    // Pill outline: hairline in onSurface reads white-on-black in dark,
    // black-on-white in light — the design in both themes, no hardcoding.
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.onSurface, width: ShopSpace.hairline),
        borderRadius: ShopRadius.pill,
      ),
      // Clips the selected half's fill to the pill curve.
      child: ClipRRect(
        borderRadius: ShopRadius.pill,
        child: Row(
          children: [
            // RTL-first = retail lands right in AR (matches the design),
            // mirrored in EN — direction-aware by construction.
            Expanded(
              child: _TierHalf(
                label: str.retail,
                selected: !wholesale,
                onTap: () => onToggle(false),
              ),
            ),
            Expanded(
              child: _TierHalf(
                label: str.wholesale,
                selected: wholesale,
                onTap: () => onToggle(true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One half of the tier segmented control: the house 44dp touch target,
/// maxLines:1 + ellipsis (R3 text-scaling rule), and a square check
/// indicator echoing the design (■ selected / □ idle). The idle half is
/// transparent (the page shows through); the selected half fills with
/// [ColorScheme.onSurface] — near-white in dark, near-black in light —
/// so both themes read correctly with no hardcoded colors.
class _TierHalf extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TierHalf({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final fg = selected ? scheme.surface : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: ShopSize.touchTarget,
          alignment: Alignment.center,
          color: selected ? scheme.onSurface : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleSmall?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                selected
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 16,
                color: fg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
