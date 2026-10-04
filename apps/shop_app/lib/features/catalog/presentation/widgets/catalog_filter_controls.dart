part of '../pages/catalog_page.dart';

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

  const _CategoryChips({
    required this.categories,
    required this.counts,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final allCount = counts.values.fold(0, (a, b) => a + b);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _chip(context, '', '${str.all} ($allCount)'),
          for (final c in categories)
            _chip(context, c, '${str.categoryLabel(c)} (${counts[c] ?? 0})'),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String key, String label) {
    final scheme = Theme.of(context).colorScheme;
    final sel = selected == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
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
