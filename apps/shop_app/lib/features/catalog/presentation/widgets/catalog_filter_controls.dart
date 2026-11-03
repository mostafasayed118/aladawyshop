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
    // ── SHOP-W4B4: website-identity panel (SHOP_IDENTITY=true only) ───────
    if (shopIdentity) return _buildIdentity(context);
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

  // ── SHOP-W4B4: website-identity filter panel (SHOP_IDENTITY=true only) ──
  // §9-06 sheet anatomy: a rule-label eyebrow (1 px line above, mono 11/600,
  // inkFaint) heading the category group. Only the PANEL placement carries
  // it (drawer/sidebar)  the mobile inline row is the page-owned compact
  // toolbar. Same BlocBuilder/state/callbacks  pixels only.
  Widget _buildIdentity(BuildContext context) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final str = context.str;
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, s) {
        final cubit = context.read<CatalogCubit>();
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 16),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.line)),
                ),
                child: Text(
                  isAr ? str.shopFilters : str.shopFilters.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: ShopFonts.mono,
                    fontFamilyFallback: const [ShopFonts.bodyArabic],
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1,
                    letterSpacing: isAr ? 0 : 1.98,
                    color: c.inkFaint,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _CategoryChips(
                categories: s.categories,
                counts: cubit.categoryCounts,
                selected: s.category,
                onPick: cubit.pickCategory,
                inPanel: true,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The 6 category chips ('' = all), horizontal scroll, 48px tall row.
/// CATALOG-UX round 2: each chip carries its product count  the shopper
/// sees the shelf size before picking.
/// R3 a11y: padded tap targets  the chips resolve to a 48dp hit box
/// (the M3 default ~32px chip read as a sub-44px target).
class _CategoryChips extends StatelessWidget {
  final List<String> categories;
  final Map<String, int> counts;
  final String selected;
  final ValueChanged<String> onPick;

  /// UX2: false = the mobile inline 48px horizontal row; true = the
  /// drawer/sidebar placement  the same chips reflow as a vertical Wrap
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
      child: ListView(scrollDirection: Axis.horizontal, children: chips),
    );
  }

  Widget _chip(BuildContext context, String key, String label) {
    final scheme = Theme.of(context).colorScheme;
    // ── SHOP-W4B4: website-identity chip (SHOP_IDENTITY=true only) ─────────
    if (shopIdentity) return _identityChip(context, key, label);
    final sel = selected == key;
    return Padding(
      // UX2: the panel's Wrap spaces the chips itself  the inline row's
      // physical trailing pad would double the gap there.
      padding: inPanel
          ? EdgeInsets.zero
          : const EdgeInsetsDirectional.only(end: 8),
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

  // ── SHOP-W4B4: website-identity chip (SHOP_IDENTITY=true only) ──────────
  // §8 option chip: square, 1 px line border, 12 px inkMuted label; selected
  // = solid red (signal) with white (signalInk) text + check. 16×8 label
  // padding per the handoff box anatomy. Same ChoiceChip type, same
  // 'name (count)' label and onPick callback  pixels only.
  Widget _identityChip(BuildContext context, String key, String label) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    final sel = selected == key;
    return Padding(
      padding: inPanel
          ? EdgeInsets.zero
          : const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: bodyFamily,
            fontSize: 12,
            color: sel ? c.signalInk : c.inkMuted,
          ),
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        selected: sel,
        showCheckmark: false,
        // R3 a11y: same padded tap target as the flag-off chip.
        materialTapTargetSize: MaterialTapTargetSize.padded,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        side: BorderSide(color: sel ? c.signal : c.line),
        backgroundColor: c.surface,
        selectedColor: c.signal,
        avatar: sel
            ? Icon(Icons.check_rounded, size: 14, color: c.signalInk)
            : null,
        onSelected: (_) => onPick(key),
      ),
    );
  }
}

/// CATALOG-UX: the shelf sort  a compact menu anchored to the current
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
    // ── SHOP-W4B4: website-identity sort (SHOP_IDENTITY=true only) ─────────
    if (shopIdentity) return _buildIdentity(context, str);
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

  // ── SHOP-W4B4: website-identity sort (SHOP_IDENTITY=true only) ──────────
  // §9-05 toolbar sort select: muted body 14/500 label + 18 sort icon;
  // menu items body 14 ink, the picked one check-tinted signal red. Same
  // MenuAnchor, same items, same onPick  pixels only.
  Widget _buildIdentity(BuildContext context, AppStrings str) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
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
                  ? Icon(Icons.check_rounded, size: 18, color: c.signal)
                  : null,
              onPressed: () => onPick(s),
              child: Text(
                label(s),
                style: TextStyle(
                  fontFamily: bodyFamily,
                  fontSize: 14,
                  color: c.ink,
                ),
              ),
            ),
        ],
        builder: (context, controller, child) => TextButton.icon(
          onPressed: controller.open,
          style: TextButton.styleFrom(
            foregroundColor: c.inkMuted,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
            ),
            textStyle: TextStyle(
              fontFamily: bodyFamily,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          icon: const Icon(Icons.sort_rounded, size: 18),
          label: Text(label(sort)),
        ),
      ),
    );
  }
}
