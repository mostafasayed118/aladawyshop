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
          child: TextField(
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
        _HistoryStatusChips(
          selected: statusFilter,
          onSelect: onStatusFilter,
        ),
        // CATALOG-UX round 9: date-window chips — the history only
        // grows; today's/this-week's orders become one tap away.
        // Distinct copy (historyAnytime) so no label collision with
        // the status row's historyAll.
        _HistoryWindowChips(
          selected: window,
          onSelect: onWindow,
        ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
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

/// CATALOG-UX round 6: the history row card (was the State's `_row`
/// method) — extracted verbatim; reorder + PDF share flow UP to the owning
/// State via callbacks. Height-sensitive: every Text keeps its exact
/// maxLines/overflow (AHEM wrap-starvation lesson — quote_viewport_test
/// probes render boxes).
class _HistoryCard extends StatelessWidget {
  final _HistoryRow r;
  final VoidCallback onReorder;
  final VoidCallback onSharePdf;

  const _HistoryCard({
    required this.r,
    required this.onReorder,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // UI-KIT-R1 adoption: localized EGP money (Arabic-Indic digits + ج.م
    // suffix in AR, "EGP" prefix in EN) replaces the bare number + token.
    final currency = AppCurrency(
      Localizations.localeOf(context).languageCode == 'ar'
          ? AppCurrencyLocale.ar
          : AppCurrencyLocale.en,
    );
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/home/quotes/${r.quote.id}'),
        // CATALOG-UX round 9: long-press copies the reference id — the key
        // a worker carries to WhatsApp/paper without opening the receipt.
        // Fire-and-forget write (never await — see receipt copy note).
        onLongPress: () {
          unawaited(Clipboard.setData(ClipboardData(text: r.quote.id)));
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(str.quoteIdCopied)));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatQuoteDate(str.pdfDate, r.quote.createdAt),
                      // maxLines:1 — the AHEM test font renders every char
                      // at full width, squeezing this Expanded to ~20px and
                      // wrapping the date into ~24 lines (row height 476px,
                      // rows sliding out of the lazy viewport). Real fonts
                      // fit one line; a genuinely narrow screen ellipsizes.
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall,
                    ),
                    // CATALOG-UX round 3: the reference id rides the row —
                    // it is what the search field matches.
                    Text(
                      r.quote.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    // CATALOG-UX round 7: the shelf names ride the row (data
                    // was already there for the search) — the worker tells
                    // orders apart without opening the receipt. First names
                    // only; a genuinely long list ellipsizes.
                    if (r.names.isNotEmpty)
                      Text(
                        r.names.join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    // B11-2: the customer identity rides the row too (same
                    // labelSmall/onSurfaceVariant family) — WHO it was for,
                    // without opening the receipt. MaxLines:1 — the AHEM
                    // wrap-starvation lesson applies to every row Text.
                    if (r.quote.customerName != null ||
                        r.quote.customerPhone != null)
                      Text(
                        '${str.pdfCustomer}: '
                        '${[?r.quote.customerName, ?r.quote.customerPhone].join(' • ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    // CATALOG-UX round 8: the tier rides the row — a mixed
                    // retail/wholesale history tells apart without opening
                    // the receipt.
                    if (r.wholesale)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            str.wholesale,
                            style: tt.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              QuoteSyncBadge(state: r.syncState),
              const SizedBox(width: AppSpacing.sm),
              // Flexible+ellipsis: the trailing icon adds ~48px of unflexed
              // width — an unflexed total starves the Expanded under the
              // AHEM test font (same wrap-starvation family as the date).
              Flexible(
                child: Text(
                  currency.format(r.total),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              // CATALOG-UX round 6: one-tap re-order straight from the row —
              // the repeated weekly order skips the receipt hop entirely.
              IconButton(
                tooltip: str.reorder,
                icon: const Icon(Icons.replay_rounded),
                onPressed: onReorder,
              ),
              // CATALOG-UX round 7: share the row's PDF straight from the
              // list — the weekly WhatsApp order never opens the receipt.
              IconButton(
                tooltip: str.pdfShare,
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: onSharePdf,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow {
  final Quote quote;
  final QuoteSyncState syncState;
  final double total;
  final bool wholesale;

  /// CATALOG-UX round 4: the shelf names of the quote's items (AR + EN) —
  /// what the search field matches besides the reference id.
  final List<String> names;

  const _HistoryRow({
    required this.quote,
    required this.syncState,
    required this.total,
    required this.wholesale,
    this.names = const [],
  });
}

/// CATALOG-UX round 9: date-window presets for the history chips.
enum _HistoryWindow { today, week }

/// B11-9: the pinned month header — floats above its month's rows while
/// they scroll (SliverPersistentHeaderDelegate, pinned: true). Opaque
/// surface background so the rows passing under it stay readable.
class _MonthHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String label;
  final TextStyle? style;

  const _MonthHeaderDelegate({required this.label, required this.style});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }

  @override
  double get maxExtent => 36;

  @override
  double get minExtent => 36;

  @override
  bool shouldRebuild(_MonthHeaderDelegate oldDelegate) =>
      oldDelegate.label != label || oldDelegate.style != style;
}

/// CATALOG-UX round 6: a history status filter chip — choice-chip look on
/// scheme containers (hard rule 2: no hardcoded colors).
class _StatusChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        // B9-5: 48dp-class touch target — the 44px rows were a ~34px tap.
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurface,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
