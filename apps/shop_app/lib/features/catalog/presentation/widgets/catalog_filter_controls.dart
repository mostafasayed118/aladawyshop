part of '../pages/catalog_page.dart';

/// UX2: the tablet-drawer / desktop-sidebar host for the category chips —
/// the SAME [_CategoryChips] the mobile shelf renders inline, reading the
/// catalog state itself so the placements can sit at the Scaffold level,
/// above the page's BlocBuilder (pack precedent _FiltersPanel(inPanel:)).
class _CatalogFilterPanel extends StatelessWidget {
  final bool inPanel;

  const _CatalogFilterPanel({required this.inPanel});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, s) {
        final cubit = context.read<CatalogCubit>();
        return Padding(
          padding: const EdgeInsets.all(16),
          child: _CategoryChips(
            categories: s.categories,
            counts: cubit.categoryCounts,
            selected: s.category,
            onPick: cubit.pickCategory,
            inPanel: inPanel,
          ),
        );
      },
    );
  }
}

/// The 6 category chips ('' = all), horizontal scroll, 48px tall row.
/// CATALOG-UX round 2: each chip carries its product count — the shopper
/// sees the shelf size before picking.
/// R3 a11y: padded tap targets — the chips resolve to a 48dp hit box
/// (the M3 default ~32px chip read as a sub-44px target).
class _CategoryChips extends StatelessWidget {
  final List<String> categories;
  final Map<String, int> counts;
  final String selected;
  final ValueChanged<String> onPick;

  /// UX2: false = the mobile inline 48px horizontal row; true = the
  /// drawer/sidebar placement — the same chips reflow as a vertical Wrap
  /// inside the narrow panel (pack precedent _FiltersPanel(inPanel:)).
  final bool inPanel;

  const _CategoryChips({
    required this.categories,
    required this.counts,
    required this.selected,
    required this.onPick,
    this.inPanel = false,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final allCount = counts.values.fold(0, (a, b) => a + b);
    final chips = [
      _chip(context, '', '${str.all} ($allCount)'),
      for (final c in categories)
        _chip(context, c, '${str.categoryLabel(c)} (${counts[c] ?? 0})'),
    ];
    if (inPanel) {
      return Wrap(spacing: 8, runSpacing: 8, children: chips);
    }
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: chips,
      ),
    );
  }

  Widget _chip(BuildContext context, String key, String label) {
    final scheme = Theme.of(context).colorScheme;
    final sel = selected == key;
    return Padding(
      // UX2: the panel's Wrap spaces the chips itself — the inline row's
      // physical trailing pad would double the gap there.
      padding: inPanel
          ? EdgeInsets.zero
          : const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: sel,
        showCheckmark: false,
        // R3 a11y: 48dp-class hit box (padded tap target).
        materialTapTargetSize: MaterialTapTargetSize.padded,
        avatar: sel
            ? Icon(Icons.check_rounded, size: 14, color: scheme.onPrimary)
            : null,
        onSelected: (_) => onPick(key),
      ),
    );
  }
}
/// CATALOG-UX: the shelf sort — a compact menu anchored to the current
/// choice (check marks it). Picking recomputes locally via [onPick] and
/// resets paging; the menu closes on selection.
class _SortBar extends StatelessWidget {
  final CatalogSort sort;
  final ValueChanged<CatalogSort> onPick;

  const _SortBar({required this.sort, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    String label(CatalogSort s) => switch (s) {
      CatalogSort.defaultOrder => str.sortDefault,
      CatalogSort.priceAsc => str.sortPriceAsc,
      CatalogSort.priceDesc => str.sortPriceDesc,
      CatalogSort.bestSellers => str.sortBestSellers,
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: MenuAnchor(
        menuChildren: [
          for (final s in CatalogSort.values)
            MenuItemButton(
              leadingIcon: s == sort
                  ? const Icon(Icons.check_rounded, size: 18)
                  : null,
              onPressed: () => onPick(s),
              child: Text(label(s)),
            ),
        ],
        builder: (context, controller, child) => TextButton.icon(
          onPressed: controller.open,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            textStyle: tt.labelLarge,
          ),
          icon: const Icon(Icons.sort_rounded, size: 18),
          label: Text(label(sort)),
        ),
      ),
    );
  }
}
