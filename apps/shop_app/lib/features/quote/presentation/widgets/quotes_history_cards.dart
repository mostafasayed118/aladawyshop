part of '../pages/quotes_history_page.dart';

/// SHOP-TRIM-2: the row-card/data half of the history library  moved
/// verbatim from quotes_history_widgets.dart under the 500L cap (AGENTS.md
/// §4 rule 8). Same part library: all classes stay private and no behavior
/// changes.

/// CATALOG-UX round 6: the history row card (was the State's `_row`
/// method)  extracted verbatim; reorder + PDF share flow UP to the owning
/// State via callbacks. Height-sensitive: every Text keeps its exact
/// maxLines/overflow (AHEM wrap-starvation lesson  quote_viewport_test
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
    // SHOP-W4B5: identity branch first  flag OFF falls through to today's
    // GlassCard row untouched (byte-identical rendering).
    if (_shopIdentity) return _buildIdentity(context, str);
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/home/quotes/${r.quote.id}'),
        // CATALOG-UX round 9: long-press copies the reference id  the key
        // a worker carries to WhatsApp/paper without opening the receipt.
        // Fire-and-forget write (never await  see receipt copy note).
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

  // UXD2: shared row members  the same widget instances both layouts
  // compose; only the arrangement differs (mechanism-only refactor).

  Widget _infoColumn(BuildContext context, AppStrings str, TextTheme tt) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatQuoteDate(str.pdfDate, r.quote.createdAt),
            // maxLines:1  the AHEM test font renders every char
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
          // was already there for the search)  the worker tells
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
          // labelSmall/onSurfaceVariant family)  WHO it was for,
          // without opening the receipt. MaxLines:1  the AHEM
          // wrap-starvation lesson applies to every row Text.
          if (r.quote.customerName != null || r.quote.customerPhone != null)
            Text(
              '${str.pdfCustomer}: '
              '${[?r.quote.customerName, ?r.quote.customerPhone].join(' • ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          // CATALOG-UX round 8: the tier rides the row  a mixed
          // retail/wholesale history tells apart without opening
          // the receipt. E4-PERLINE: a mixed quote's pill says tierMixed.
          if (r.wholesale || r.tierMixed)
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
                  r.tierMixed ? str.tierMixed : str.wholesale,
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
    // Flexible+ellipsis: the trailing icon adds ~48px of unflexed
    // width  an unflexed total starves the Expanded under the
    // AHEM test font (same wrap-starvation family as the date).
    return Flexible(
      child: Text(
        '${formatMoney(r.total)} ${context.str.egp}',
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
  // list  the weekly WhatsApp order never opens the receipt.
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

  /// E4-PERLINE: the quote's item tiers disagree  the pill says tierMixed
  /// and [total] IS the snapshot sum. Legacy all-null rows: false.
  final bool tierMixed;

  /// CATALOG-UX round 4: the shelf names of the quote's items (AR + EN) —
  /// what the search field matches besides the reference id.
  final List<String> names;

  const _HistoryRow({
    required this.quote,
    required this.syncState,
    required this.total,
    required this.wholesale,
    this.tierMixed = false,
    this.names = const [],
  });
}

/// CATALOG-UX round 9: date-window presets for the history chips.
enum _HistoryWindow { today, week }

/// B11-9: the pinned month header  floats above its month's rows while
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

/// CATALOG-UX round 6: a history status filter chip  choice-chip look on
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
    // SHOP-W4B5: identity branch first  flag OFF renders today's
    // choice-chip look untouched (byte-identical).
    if (_shopIdentity) return _buildIdentity(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        // B9-5: 48dp-class touch target  the 44px rows were a ~34px tap.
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

// ── SHOP-W4B5: website-identity history row (SHOP_IDENTITY=true only) ──────
// Mirror of the handoff §8 spec list + §9-16 phone rows on the ShopSurface
// tokens: each datum is a stacked row  label (13, inkMuted) over value —
// 12 px padding, 1 px bottom rule per row (§8 "1 px bottom lines"). The id
// is mono 13, the total mono 14/500 via W2's formatMoney (LATIN digits —
// §3.1/§12.3), the tier and sync state ride §8 tags (mono 10, UPPERCASE in
// EN; ACTIVE states = solid ink block with surface text).
//
// Behavior is UNTOUCHED  pixels only: the same InkWell tap (push receipt) +
// long-press copy (same fire-and-forget clipboard + snackbar) + reorder/PDF
// callbacks; the date renders the house formatQuoteDate string verbatim (no
// new date logic); the same QuoteSyncState value feeds the shared
// quoteSyncLabel copy (NO status MAPPING changes).
//
// MISSING LABELS (frozen l10n): the item-names row has no "Items" getter —
// it renders value-only (no label, nothing hardcoded).
Widget _identityLabelRow(
  BuildContext context,
  ShopSurfaceColors c, {
  required Widget value,
  String? label,
}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    border: Border(bottom: BorderSide(color: c.line)),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (label != null) ...[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _identityText(context, c, 13, color: c.inkMuted),
        ),
        const SizedBox(height: 2),
      ],
      value,
    ],
  ),
);

/// SHOP-W4B5 identity text styles  verbatim twin of W4B3's quote-page
/// helper (private to that library  part files cannot import it), plus the
/// bodyArabic fallback on mono so Arabic inside a mono row renders.
TextStyle _identityText(
  BuildContext context,
  ShopSurfaceColors c,
  double size, {
  bool mono = false,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
}) => TextStyle(
  fontFamily: mono
      ? ShopFonts.mono
      : Directionality.of(context) == TextDirection.rtl
      ? ShopFonts.bodyArabic
      : ShopFonts.bodyLatin,
  fontFamilyFallback: mono ? const [ShopFonts.bodyArabic] : null,
  fontSize: size,
  fontWeight: weight,
  height: height,
  fontFeatures: mono ? const [FontFeature.tabularFigures()] : null,
  color: color ?? c.ink,
);

/// §8 tag (mono 10, 8×4 padding, 1 px line border)  verbatim twin of
/// W4B3's tag helper. `solidInk` = the §8 Bestseller tag (solid ink block,
/// surface text  the brief's ACTIVE state); `danger` = 1 px destructive
/// border + destructive ink. Arabic never uppercases.
Widget _identityTag(
  BuildContext context,
  String label, {
  bool solidInk = false,
  bool danger = false,
}) {
  final c = ShopSurface.of(context);
  final isAr = Directionality.of(context) == TextDirection.rtl;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: solidInk ? c.ink : c.surface,
      border: Border.all(
        color: solidInk ? c.ink : (danger ? c.destructive : c.line),
      ),
    ),
    child: Text(
      isAr ? label : label.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: ShopFonts.mono,
        fontFamilyFallback: const [ShopFonts.bodyArabic],
        fontSize: 10,
        height: 1.5,
        letterSpacing: isAr ? 0 : 0.5,
        color: solidInk ? c.surface : (danger ? c.destructive : c.inkMuted),
      ),
    ),
  );
}

/// The row's sync state as an identity chip  the SAME QuoteSyncState →
/// copy mapping (quoteSyncLabel); pixels only: active states (synced/
/// confirmed/ordered) = solid ink block, queued = 1 px line tag, failed/
/// cancelled = destructive outline.
Widget _identitySyncChip(BuildContext context, QuoteSyncState state) {
  final active =
      state == QuoteSyncState.synced ||
      state == QuoteSyncState.confirmed ||
      state == QuoteSyncState.ordered;
  final danger =
      state == QuoteSyncState.failed || state == QuoteSyncState.cancelled;
  return _identityTag(
    context,
    quoteSyncLabel(state, context.str),
    solidInk: active,
    danger: danger,
  );
}

extension on _HistoryCard {
  // ── SHOP-W4B5: the identity row body (SHOP_IDENTITY=true only) ───────────
  // Stacked label/value rows, newest-quote data UNCHANGED (same fields, same
  // conditions, same joins as the flag-off column).
  Widget _buildIdentity(BuildContext context, AppStrings str) {
    final c = ShopSurface.of(context);
    return InkWell(
      borderRadius: BorderRadius.zero,
      onTap: () => context.push('/home/quotes/${r.quote.id}'),
      // CATALOG-UX round 9: long-press copies the reference id  the exact
      // flag-off handler (fire-and-forget clipboard + snackbar).
      onLongPress: () {
        unawaited(Clipboard.setData(ClipboardData(text: r.quote.id)));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(str.quoteIdCopied)));
      },
      child: Column(
        children: [
          // Date  the house formatQuoteDate string verbatim (it carries its
          // own label; a stacked label would duplicate it), value-only row.
          _identityLabelRow(
            context,
            c,
            value: Text(
              formatQuoteDate(str.pdfDate, r.quote.createdAt),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _identityText(context, c, 13, weight: FontWeight.w600),
            ),
          ),
          _identityLabelRow(
            context,
            c,
            label: str.pdfCode,
            value: Text(
              r.quote.id,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _identityText(context, c, 13, mono: true),
            ),
          ),
          if (r.names.isNotEmpty)
            _identityLabelRow(
              context,
              c,
              value: Text(
                r.names.join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _identityText(context, c, 13, color: c.inkMuted),
              ),
            ),
          if (r.quote.customerName != null || r.quote.customerPhone != null)
            _identityLabelRow(
              context,
              c,
              label: str.pdfCustomer,
              value: Text(
                [?r.quote.customerName, ?r.quote.customerPhone].join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _identityText(context, c, 13),
              ),
            ),
          // E4-PERLINE: mixed-aware tag  legacy all-null rows keep the
          // inference tag exactly as before.
          if (r.wholesale || r.tierMixed)
            _identityLabelRow(
              context,
              c,
              value: _identityTag(
                context,
                r.tierMixed ? str.tierMixed : str.wholesale,
              ),
            ),
          // §9-16 row total  mono 14/500 LATIN via W2's formatMoney.
          _identityLabelRow(
            context,
            c,
            label: str.total,
            value: Text(
              '${formatMoney(r.total)} ${str.egp}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _identityText(
                context,
                c,
                14,
                mono: true,
                weight: FontWeight.w500,
              ),
            ),
          ),
          // Status chip + the SAME actions (tooltips/callbacks untouched).
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _identitySyncChip(context, r.syncState),
                const Spacer(),
                _reorderButton(str),
                _sharePdfButton(str),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on _StatusChip {
  // ── SHOP-W4B5: identity filter chip (SHOP_IDENTITY=true only) ────────────
  // §8 chip/tag hybrid per the brief: mono 10 UPPERCASE (EN), inactive = 1 px
  // line border + inkMuted, ACTIVE = solid ink block with surface text.
  // Same 48dp-class tap target (B9-5) and the same onTap.
  Widget _buildIdentity(BuildContext context) {
    final c = ShopSurface.of(context);
    final isAr = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: InkWell(
        borderRadius: BorderRadius.zero,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? c.ink : c.surface,
            border: Border.all(color: selected ? c.ink : c.line),
          ),
          alignment: Alignment.center,
          child: Text(
            isAr ? label : label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: ShopFonts.mono,
              fontFamilyFallback: const [ShopFonts.bodyArabic],
              fontSize: 10,
              height: 1.5,
              letterSpacing: isAr ? 0 : 0.5,
              fontWeight: FontWeight.w500,
              color: selected ? c.surface : c.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
