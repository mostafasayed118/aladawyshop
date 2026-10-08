part of '../pages/quotes_history_page.dart';

/// SHOP-SLIM-2: the loaded history body — search field, the two chip rows,
/// and the month-grouped scroll view. All filter state lives in the owning
/// State; every change flows up through callbacks.
class _HistoryContent extends StatelessWidget {
  final TextEditingController searchController;
  final bool queryEmpty;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final QuoteSyncState? statusFilter;
  final ValueChanged<QuoteSyncState?> onStatusFilter;
  final _HistoryWindow? window;
  final ValueChanged<_HistoryWindow?> onWindow;
  final List<({String month, List<_HistoryRow> rows})> groups;
  final Future<void> Function() onRefresh;
  final VoidCallback onScrollEnd;
  final void Function(Quote quote) onReorder;
  final void Function(_HistoryRow row) onSharePdf;

  const _HistoryContent({
    required this.searchController,
    required this.queryEmpty,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.statusFilter,
    required this.onStatusFilter,
    required this.window,
    required this.onWindow,
    required this.groups,
    required this.onRefresh,
    required this.onScrollEnd,
    required this.onReorder,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            0,
          ),
          // SHOP-W4B5: identity branch first — flag OFF renders today's
          // ambient TextField untouched (byte-identical).
          child: _shopIdentity
              ? _identitySearchField(context, str)
              : TextField(
                  controller: searchController,
                  onChanged: onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: str.searchQuotes,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: queryEmpty
                        ? null
                        : IconButton(
                            tooltip: str.clearFilters,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: onClearSearch,
                          ),
                  ),
                ),
        ),
        // CATALOG-UX round 6: status filter chips — the history only
        // grows; the failed/syncing slices are one tap away. Chip
        // labels share the badge copy (quoteSyncLabel) so the two
        // never diverge.
        _HistoryStatusChips(selected: statusFilter, onSelect: onStatusFilter),
        // CATALOG-UX round 9: date-window chips — the history only
        // grows; today's/this-week's orders become one tap away.
        // Distinct copy (historyAnytime) so no label collision with
        // the status row's historyAll.
        _HistoryWindowChips(selected: window, onSelect: onWindow),
        Expanded(
          child: groups.isEmpty
              ? AdawyEmptyState(
                  title: str.shopNoResults,
                  icon: Icons.search_off_rounded,
                )
              : _HistoryScrollView(
                  groups: groups,
                  onRefresh: onRefresh,
                  onScrollEnd: onScrollEnd,
                  onReorder: onReorder,
                  onSharePdf: onSharePdf,
                ),
        ),
      ],
    );
  }
}

/// CATALOG-UX round 6: the status filter chip row — verbatim from the old
/// build (historyAll + one chip per QuoteSyncState).
class _HistoryStatusChips extends StatelessWidget {
  final QuoteSyncState? selected;
  final ValueChanged<QuoteSyncState?> onSelect;

  const _HistoryStatusChips({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xs,
        ),
        children: [
          _StatusChip(
            label: str.historyAll,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final s in QuoteSyncState.values)
            _StatusChip(
              label: quoteSyncLabel(s, str),
              selected: selected == s,
              onTap: () => onSelect(s),
            ),
        ],
      ),
    );
  }
}

/// CATALOG-UX round 9: the date-window chip row — verbatim from the old
/// build (historyAnytime/today/week).
class _HistoryWindowChips extends StatelessWidget {
  final _HistoryWindow? selected;
  final ValueChanged<_HistoryWindow?> onSelect;

  const _HistoryWindowChips({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xs,
        ),
        children: [
          _StatusChip(
            label: str.historyAnytime,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          _StatusChip(
            label: str.historyToday,
            selected: selected == _HistoryWindow.today,
            onTap: () => onSelect(_HistoryWindow.today),
          ),
          _StatusChip(
            label: str.historyWeek,
            selected: selected == _HistoryWindow.week,
            onTap: () => onSelect(_HistoryWindow.week),
          ),
        ],
      ),
    );
  }
}

/// The month-grouped sliver tree — verbatim from the old build's
/// RefreshIndicator + NotificationListener + CustomScrollView.
class _HistoryScrollView extends StatelessWidget {
  final List<({String month, List<_HistoryRow> rows})> groups;
  final Future<void> Function() onRefresh;
  final VoidCallback onScrollEnd;
  final void Function(Quote quote) onReorder;
  final void Function(_HistoryRow row) onSharePdf;

  const _HistoryScrollView({
    required this.groups,
    required this.onRefresh,
    required this.onScrollEnd,
    required this.onReorder,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return RefreshIndicator(
      // SHOP-R1: pull-to-refresh rides the EXISTING refresh
      // action — the QUOTES-LIFECYCLE silent refresh path
      // (statuses re-read + the current window re-derived).
      // AlwaysScrollable so a short history still accepts
      // the pull. (The catalog shelf is already wired —
      // catalog_page.dart RefreshIndicator → pullCatalog.)
      onRefresh: onRefresh,
      child: NotificationListener<ScrollEndNotification>(
        // SHOP-PERF P1: scroll-end load-earlier (catalog
        // loadMore precedent). extentAfter > 0 makes
        // mid-list scroll-ends no-ops; past the head
        // _hasEarlier is false and the fetch is a no-op —
        // a short last page can retrigger harmlessly.
        onNotification: (n) {
          if (n.metrics.extentAfter == 0) onScrollEnd();
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                0,
              ),
            ),
            for (final (:month, :rows) in groups) ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                sliver: SliverPersistentHeader(
                  pinned: true,
                  delegate: _MonthHeaderDelegate(
                    label: month,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.sm,
                  AppSpacing.xl,
                  AppSpacing.sm,
                ),
                sliver: SliverList.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) => _HistoryCard(
                    r: rows[i],
                    onReorder: () => onReorder(rows[i].quote),
                    onSharePdf: () => onSharePdf(rows[i]),
                  ),
                ),
              ),
            ],
            const SliverPadding(
              padding: EdgeInsets.only(bottom: AppSpacing.xl),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SHOP-W4B5: website-identity search field (SHOP_IDENTITY=true only) ─────
// Mirror of W4B4's toolbar field recipe on the §8 theme contract: square,
// transparent fill, 1 px lineControl border (focused = 2 px ink), 40×40 icon
// slots. EVERY controller/callback/tooltip/icon is the flag-off one —
// pixels only; the page-owned debounce/filter logic is untouched.
extension on _HistoryContent {
  Widget _identitySearchField(BuildContext context, AppStrings str) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final bodyFamily = isAr ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    OutlineInputBorder edge(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: searchController,
      onChanged: onSearchChanged,
      textInputAction: TextInputAction.search,
      cursorColor: c.ink,
      style: TextStyle(fontFamily: bodyFamily, fontSize: 14, color: c.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintText: str.searchQuotes,
        hintStyle: TextStyle(
          fontFamily: bodyFamily,
          fontSize: 14,
          color: c.inkFaint,
        ),
        prefixIcon: const Icon(Icons.search_rounded, size: ShopSize.icon),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        // Same structure as the flag-off suffix: clear-when-text — same
        // tooltip, same callback.
        suffixIcon: queryEmpty
            ? null
            : IconButton(
                tooltip: str.clearFilters,
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 40,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.close_rounded,
                  size: ShopSize.iconHeader,
                  color: c.inkMuted,
                ),
                onPressed: onClearSearch,
              ),
        border: edge(c.lineControl),
        enabledBorder: edge(c.lineControl),
        focusedBorder: edge(c.ink, 2),
      ),
    );
  }
}
