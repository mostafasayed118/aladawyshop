part of '../pages/quote_receipt_page.dart';

/// Bidi isolation for the embedded phone run (L10N-MANDATE-2): LRI…PDI
/// keeps a grouped phone in logical order inside the RTL customer line.
/// In-file twin of `shared/utils/bidi_isolate.dart`  part files cannot
/// import, and the parent library is outside this task's file grant.
String? _ltrPhone(String? v) => v == null ? null : '\u2066$v\u2069';

class _ReceiptBody extends StatelessWidget {
  final QuoteReceiptData data;

  /// Displayed sync state  usually [QuoteReceiptData.syncState], overridden
  /// to queued while a retry runs / after one returns (SHOP-QUOTE-RETRY).
  final QuoteSyncState syncState;

  /// Non-null ONLY in the failed state  the retry CTA (SHOP-QUOTE-RETRY).
  final VoidCallback? onRetry;

  /// B11-6: non-null ONLY for a synced, still-'sent' quote  the edit-sheet
  /// CTA (update_quote). Null = the edit path is hidden entirely.
  final VoidCallback? onEdit;
  final VoidCallback onPreview;
  final VoidCallback onShare;

  const _ReceiptBody({
    required this.data,
    required this.syncState,
    required this.onPreview,
    required this.onShare,
    this.onRetry,
    this.onEdit,
  });

  /// CATALOG-UX round 5: re-order  the past quote's items go back into the
  /// cart against the CURRENT shelf. The snap/skip math lives in the shared
  /// [reorderQuoteLines] helper (the history rows reuse it  round 6).
  void _reorder(BuildContext context) {
    final cart = context.read<CartCubit>();
    final lines = reorderQuoteLines(items: data.items, shelf: data.products);
    for (final l in lines) {
      cart.addQty(l.product, l.qty);
    }
    final added = lines.length;
    final messenger = ScaffoldMessenger.of(context);
    if (added == 0) {
      messenger.showSnackBar(
        SnackBar(content: Text(context.str.reorderMissing)),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(context.str.reorderAdded(added))),
    );
    context.push('/home/quote');
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final quote = data.quote;
    // SHOP-W4B5: identity branch first  flag OFF falls through to today's
    // body untouched (byte-identical rendering).
    if (_shopIdentity) return _buildIdentity(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                formatQuoteDate(str.pdfDate, quote.createdAt),
                style: tt.titleMedium,
              ),
            ),
            QuoteSyncBadge(state: syncState),
          ],
        ),
        // CATALOG-UX round 9: the reference id finally rides the receipt —
        // copy button beside it, and the submission tier mirrors the
        // history row's pill so the two screens read the same.
        Row(
          children: [
            Expanded(
              child: Text(
                quote.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            // E4-PERLINE: a mixed quote's pill says tierMixed  an all-null
            // legacy quote keeps the inference pill untouched.
            if (data.wholesale || data.tierMixed)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    data.tierMixed ? str.tierMixed : str.wholesale,
                    style: tt.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: str.copyQuoteId,
              icon: const Icon(Icons.copy_rounded, size: 20),
              // B9-5 / round-9 lesson: do NOT await the clipboard  the
              // write is fire-and-forget (and in test FakeAsync the
              // channel reply would never arrive, stalling the snackbar).
              onPressed: () {
                unawaited(Clipboard.setData(ClipboardData(text: quote.id)));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(str.quoteIdCopied)));
              },
            ),
          ],
        ),
        // B10-1: the customer identity rides the receipt when set  the
        // office knows WHO the order is for without opening the PDF.
        if (quote.customerName != null || quote.customerPhone != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              children: [
                // R3: Expanded so a long identity line ellipsizes instead of
                // overflowing the Row (the delivery line below is the twin).
                Expanded(
                  child: Text(
                    '${str.pdfCustomer}: '
                    '${[?quote.customerName, ?_ltrPhone(quote.customerPhone)].join(' • ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // B11-6: the delivery texts ride the receipt when set (update_quote
        // round-trips them; the pull mirrors them back).
        if (quote.deliveryAddress != null || quote.deliverySlot != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${str.deliveryAddress}: '
                    '${[?quote.deliveryAddress, ?quote.deliverySlot].join(' • ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('quote_receipt_retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(str.shopQuoteRetry),
            ),
          ),
        ],
        if (onEdit != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: const Key('quote_receipt_edit'),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(str.quoteEditTitle),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          child: Column(
            children: [
              for (final i in data.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  // R3 text-scaling resilience: bounded lines  inflated
                  // fonts can't wrap a row title into a page-tall block
                  // (AHEM wrap-starvation lesson).
                  title: Text(
                    str.productName(
                      data.products[i.productId]?.nameAr ?? '—',
                      data.products[i.productId]?.nameEn ?? '—',
                    ),
                    style: tt.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${formatMoney(i.qty)} × ${formatMoney(i.priceSnapshot)}',
                    style: tt.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    '${formatMoney(i.priceSnapshot * i.qty)} ${str.egp}',
                    style: tt.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${str.total} (${str.retail}): '
                  '${formatMoney(quote.totalRetail)} ${str.egp}',
                  style: tt.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${str.total} (${str.wholesale}): '
                  '${formatMoney(quote.totalWholesale)} ${str.egp}',
                  style: tt.titleSmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // CATALOG-UX round 5: the primary action  repeat last week's order
        // in one tap (items re-join the cart at their CURRENT floors).
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('quote_receipt_reorder'),
            onPressed: () => _reorder(context),
            icon: const Icon(Icons.replay_circle_filled_outlined),
            label: Text(str.reorder),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: onPreview,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(str.pdfPreview),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.share_outlined),
                label: Text(str.pdfShare),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => context.push('/home/quotes'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(str.shopQuotesTitle),
          ),
        ),
      ],
    );
  }
}

// ── SHOP-W4B5: website-identity receipt (SHOP_IDENTITY=true only) ──────────
// Mirror of the handoff §9-11/§9-16 anatomy on the ShopSurface tokens:
// header = date + sync chip (mono 10, ACTIVE states = solid ink block) +
// mono order number with the SAME copy button + name/phone line; the line
// rows follow §8 "Quote line" (80×80 image on surfaceRaised behind a 1 px
// line fence · name 14/600 + "Code <code>" mono 11 inkFaint · qty × unit
// price mono 10 · line total mono 14/500, 20 px vertical padding, 1 px
// bottom rule); TOTAL = mono 24/500 via W2's formatMoney (LATIN digits —
// §3.1/§12.3) with the currency AFTER the number (§11) and the submitted
// tier's STORED total (no recompute  the same stored column the flag-off
// card reads); the delivery line is the notes surface.
//
// Behavior is UNTOUCHED  pixels only: the retry/edit/reorder CTAs carry
// the SAME keys/conditions/closures, the copy button the SAME tooltip/
// fire-and-forget handler, and the PDF preview/share + history buttons are
// the flag-off widget code verbatim (logic-adjacent  not restyled here).
//
// MISSING LABELS (frozen l10n): the §9-04 prices-note sentence has no
// getter  skipped; the §8 "/ pack" unit sub-line is skipped (the unit
// label rides the LIVE product while these prices are SNAPSHOTS  showing
// the snapshot qty × snapshot price only avoids mixing clocks).
extension on _ReceiptBody {
  Widget _buildIdentity(BuildContext context) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final quote = data.quote;
    final tierTotal = data.wholesale ? quote.totalWholesale : quote.totalRetail;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                formatQuoteDate(str.pdfDate, quote.createdAt),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _identityText(context, c, 13, weight: FontWeight.w600),
              ),
            ),
            _identitySyncChip(context, syncState),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                quote.id,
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
            IconButton(
              tooltip: str.copyQuoteId,
              icon: const Icon(Icons.copy_rounded, size: 20),
              // B9-5 / round-9 lesson: do NOT await the clipboard  the
              // write is fire-and-forget (same flag-off handler).
              onPressed: () {
                unawaited(Clipboard.setData(ClipboardData(text: quote.id)));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(str.quoteIdCopied)));
              },
            ),
          ],
        ),
        // B10-1: the customer identity rides the receipt when set.
        if (quote.customerName != null || quote.customerPhone != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              '${str.pdfCustomer}: '
              '${[?quote.customerName, ?_ltrPhone(quote.customerPhone)].join(' • ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _identityText(context, c, 13, color: c.inkMuted),
            ),
          ),
        // B11-6: the delivery texts ride the receipt when set  the notes
        // surface.
        if (quote.deliveryAddress != null || quote.deliverySlot != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              '${str.deliveryAddress}: '
              '${[?quote.deliveryAddress, ?quote.deliverySlot].join(' • ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _identityText(context, c, 13, color: c.inkMuted),
            ),
          ),
        // E4-PERLINE: mixed-aware tag  legacy all-null quotes keep the
        // inference tag exactly as before.
        if (data.wholesale || data.tierMixed)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _identityTag(
                context,
                data.tierMixed ? str.tierMixed : str.wholesale,
              ),
            ),
          ),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('quote_receipt_retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(str.shopQuoteRetry),
            ),
          ),
        ],
        if (onEdit != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: const Key('quote_receipt_edit'),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(str.quoteEditTitle),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        // §8 quote-line anatomy (read-only): image · name + code · qty ×
        // snapshot price · line total  20 px vertical padding, 1 px bottom
        // rule per row. Same products map + name join as the flag-off card.
        for (final i in data.items)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: ShopSize.lineThumb,
                  height: ShopSize.lineThumb,
                  decoration: BoxDecoration(
                    color: c.surfaceRaised,
                    border: Border.all(color: c.line),
                  ),
                  child: AdawyProductImage(
                    imageUrl: data.products[i.productId]?.imagePath ?? '',
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Icon(
                      Icons.inventory_2_rounded,
                      color: c.inkMuted,
                      size: 40,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        str.productName(
                          data.products[i.productId]?.nameAr ?? '—',
                          data.products[i.productId]?.nameEn ?? '—',
                        ),
                        style: _identityText(
                          context,
                          c,
                          14,
                          weight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${str.pdfCode} ${data.products[i.productId]?.code ?? '—'}',
                        style: _identityText(
                          context,
                          c,
                          11,
                          mono: true,
                          color: c.inkFaint,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${formatMoney(i.qty)} × ${formatMoney(i.priceSnapshot)}',
                        style: _identityText(
                          context,
                          c,
                          10,
                          mono: true,
                          color: c.inkMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // E4-PERLINE: ONLY a mixed quote tags its rows  each
                      // stamped line names its own tier (an unstamped/
                      // legacy row renders no tag).
                      if (data.tierMixed && i.tier != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: _identityTag(
                            context,
                            i.tier == 'wholesale'
                                ? str.wholesale
                                : str.retail,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${formatMoney(i.priceSnapshot * i.qty)} ${str.egp}',
                  style: _identityText(
                    context,
                    c,
                    14,
                    mono: true,
                    weight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        // §9-11: TOTAL (mono 24)  same Wrap recipe as the W4B3 footer
        // (spaceBetween, overflow-safe runs); the submitted tier's STORED
        // total + tier tag. E4-PERLINE: a mixed quote's payable line reads
        // the snapshot sum labeled tierMixed (the stored tier total is the
        // submit default, meaningless once the lines disagree).
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              str.total,
              style: _identityText(context, c, 14, weight: FontWeight.w600),
            ),
            _identityTag(
              context,
              data.tierMixed
                  ? str.tierMixed
                  : (data.wholesale ? str.wholesale : str.retail),
            ),
            Text(
              '${formatMoney(data.tierMixed ? data.snapshotSum : tierTotal)} ${str.egp}',
              style: _identityText(
                context,
                c,
                24,
                mono: true,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // CATALOG-UX round 5: the primary action  SAME key + closure.
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('quote_receipt_reorder'),
            onPressed: () => _reorder(context),
            icon: const Icon(Icons.replay_circle_filled_outlined),
            label: Text(str.reorder),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        // PDF preview/share + history  the flag-off widget code VERBATIM
        // (share/PDF buttons untouched; logic-adjacent).
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: onPreview,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(str.pdfPreview),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.share_outlined),
                label: Text(str.pdfShare),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => context.push('/home/quotes'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(str.shopQuotesTitle),
          ),
        ),
      ],
    );
  }
}

// ── SHOP-W4B5: identity helpers (SHOP_IDENTITY=true only) ──────────────────

/// SHOP-W4B5 identity text styles  verbatim twin of W4B3/W4B5-history's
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

/// The receipt's sync state as an identity chip  the SAME QuoteSyncState →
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
