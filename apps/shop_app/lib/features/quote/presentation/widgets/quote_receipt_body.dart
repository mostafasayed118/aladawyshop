part of '../pages/quote_receipt_page.dart';

class _ReceiptBody extends StatelessWidget {
  final QuoteReceiptData data;

  /// Displayed sync state — usually [QuoteReceiptData.syncState], overridden
  /// to queued while a retry runs / after one returns (SHOP-QUOTE-RETRY).
  final QuoteSyncState syncState;

  /// Non-null ONLY in the failed state — the retry CTA (SHOP-QUOTE-RETRY).
  final VoidCallback? onRetry;

  /// B11-6: non-null ONLY for a synced, still-'sent' quote — the edit-sheet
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

  /// CATALOG-UX round 5: re-order — the past quote's items go back into the
  /// cart against the CURRENT shelf. The snap/skip math lives in the shared
  /// [reorderQuoteLines] helper (the history rows reuse it — round 6).
  void _reorder(BuildContext context) {
    final cart = context.read<CartCubit>();
    final lines = reorderQuoteLines(
      items: data.items,
      shelf: data.products,
    );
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
    // UI-KIT-R1 adoption: localized EGP money (Arabic-Indic digits + ج.م
    // suffix in AR, "EGP" prefix in EN) replaces the bare number + token.
    final currency = AppCurrency(
      Localizations.localeOf(context).languageCode == 'ar'
          ? AppCurrencyLocale.ar
          : AppCurrencyLocale.en,
    );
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
            if (data.wholesale)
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
                    str.wholesale,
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
              // B9-5 / round-9 lesson: do NOT await the clipboard — the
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
        // B10-1: the customer identity rides the receipt when set — the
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
                    '${[
                      ?quote.customerName,
                      ?quote.customerPhone,
                    ].join(' • ')}',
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
                    '${[
                      ?quote.deliveryAddress,
                      ?quote.deliverySlot,
                    ].join(' • ')}',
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
                  // R3 text-scaling resilience: bounded lines — inflated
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
                    '${i.qty} × ${currency.format(i.priceSnapshot)}',
                    style: tt.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    currency.format(i.priceSnapshot * i.qty),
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
                  '${currency.format(quote.totalRetail)}',
                  style: tt.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${str.total} (${str.wholesale}): '
                  '${currency.format(quote.totalWholesale)}',
                  style: tt.titleSmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // CATALOG-UX round 5: the primary action — repeat last week's order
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
