import 'package:flutter/material.dart';

import '../src/responsive/adawy_grid.dart';

/// One selectable option rendered by [AdawyOptionCardGrid] — the minimal
/// shared shape both wizard option models map onto. [hint] is optional
/// secondary copy shown under the label (single-select mode only).
class AdawyOptionCardData {
  final String id;
  final String label;
  final String? hint;

  const AdawyOptionCardData({
    required this.id,
    required this.label,
    this.hint,
  });
}

/// Single/multi-select grid of option cards (WIZARD-GRID extraction, 2026-10-04):
/// 2 columns on mobile, 3 from tablet up (the wizard side panel already took
/// its share of the window — LOCAL pane decision via adawyGridColumns).
///
/// Selection = membership in [selectedIds]; in `multi` mode selected cards
/// show a leading check icon on one row, otherwise the card is a label-over-
/// hint column. Every card text is maxLines:1 + ellipsis (AHEM wrap-starvation
/// lesson: test fonts render each char at full fontSize width — squeezed texts
/// must ellipsize instead of wrapping into tall rows; no visual change on real
/// devices).
class AdawyOptionCardGrid extends StatelessWidget {
  final List<AdawyOptionCardData> options;
  final Set<String> selectedIds;
  final ValueChanged<String> onSelect;

  /// Multi-select presentation: selected cards show a check icon and the
  /// label sits on a single row (pack extras step). Single-select (default)
  /// is the label-over-hint column (both wizards' choice steps).
  final bool multi;

  const AdawyOptionCardGrid({
    super.key,
    required this.options,
    required this.selectedIds,
    required this.onSelect,
    this.multi = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = adawyGridColumns(
          constraints.maxWidth,
          mobileColumns: 2,
          tabletColumns: 3,
          desktopColumns: 3,
        );
        final cardWidth = (constraints.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            for (final option in options)
              SizedBox(
                width: cardWidth,
                child: _AdawyOptionCard(
                  option: option,
                  selected: selectedIds.contains(option.id),
                  multi: multi,
                  onTap: () => onSelect(option.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AdawyOptionCard extends StatelessWidget {
  final AdawyOptionCardData option;
  final bool selected;
  final bool multi;
  final VoidCallback onTap;

  const _AdawyOptionCard({
    required this.option,
    required this.selected,
    required this.onTap,
    this.multi = false,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final labelColor = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? scheme.secondaryContainer
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? scheme.secondary : scheme.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: multi
            ? Row(
                children: [
                  if (selected)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: scheme.secondary,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall?.copyWith(color: labelColor),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.titleSmall?.copyWith(color: labelColor),
                  ),
                  if (option.hint != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      option.hint!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
