part of '../pages/quotes_history_page.dart';

/// SHOP-TRIM-2: the row-card/data half of the history library — moved
/// verbatim from quotes_history_widgets.dart under the 500L cap (AGENTS.md
/// §4 rule 8). Same part library: all classes stay private and no behavior
/// changes.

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
          // UXD2: at high text scale the unflexed trailing cluster (sync
          // badge + 2 IconButtons + spacing) starves the Expanded column
          // and the Flexible total (audit probe: 111px overflow @375 @2.0,
          // both texts ellipsizing together). High scale only: the actions
          // drop to a second line so the info column and total each get a
          // full row's width. Scale 1.0 renders the original single Row —
          // pixel-identical.
          child: MediaQuery.textScalerOf(context).scale(1.0) > 1.4
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _infoColumn(context, str, tt),
                        _totalText(context, tt),
                      ],
                    ),
                    Row(
                      children: [
                        QuoteSyncBadge(state: r.syncState),
                        const SizedBox(width: AppSpacing.sm),
                        _reorderButton(str),
                        _sharePdfButton(str),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    _infoColumn(context, str, tt),
                    QuoteSyncBadge(state: r.syncState),
                    const SizedBox(width: AppSpacing.sm),
                    _totalText(context, tt),
                    _reorderButton(str),
                    _sharePdfButton(str),
                  ],
                ),
        ),
      ),
    );
  }

  // UXD2: shared row members — the same widget instances both layouts
  // compose; only the arrangement differs (mechanism-only refactor).

  Widget _infoColumn(BuildContext context, AppStrings str, TextTheme tt) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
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
            style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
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
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          // B11-2: the customer identity rides the row too (same
          // labelSmall/onSurfaceVariant family) — WHO it was for,
          // without opening the receipt. MaxLines:1 — the AHEM
          // wrap-starvation lesson applies to every row Text.
          if (r.quote.customerName != null || r.quote.customerPhone != null)
            Text(
              '${str.pdfCustomer}: '
              '${[?r.quote.customerName, ?r.quote.customerPhone].join(' • ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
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
    );
  }

  Widget _totalText(BuildContext context, TextTheme tt) {
    // UI-KIT-R1 adoption: localized EGP money (Arabic-Indic digits + ج.م
    // suffix in AR, "EGP" prefix in EN) replaces the bare number + token.
    final currency = AppCurrency(
      Localizations.localeOf(context).languageCode == 'ar'
          ? AppCurrencyLocale.ar
          : AppCurrencyLocale.en,
    );
    // Flexible+ellipsis: the trailing icon adds ~48px of unflexed
    // width — an unflexed total starves the Expanded under the
    // AHEM test font (same wrap-starvation family as the date).
    return Flexible(
      child: Text(
        currency.format(r.total),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w900),
      ),
    );
  }

  // CATALOG-UX round 6: one-tap re-order straight from the row —
  // the repeated weekly order skips the receipt hop entirely.
  Widget _reorderButton(AppStrings str) => IconButton(
    tooltip: str.reorder,
    icon: const Icon(Icons.replay_rounded),
    onPressed: onReorder,
  );

  // CATALOG-UX round 7: share the row's PDF straight from the
  // list — the weekly WhatsApp order never opens the receipt.
  Widget _sharePdfButton(AppStrings str) => IconButton(
    tooltip: str.pdfShare,
    icon: const Icon(Icons.ios_share_rounded),
    onPressed: onSharePdf,
  );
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
