import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/reorder.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/quote/services/quote_share.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/injection.dart';

/// TASK SHOP-RECEIPT (audit option B — client-only): the receipt for one
/// locally persisted quote. Reads ONLY local rows — quotes via
/// [QuoteRepository.byId], items via [QuoteItemRepository.byQuote], product
/// names from the shelf, and the outbox row for the sync badge. No new
/// server surface (the quotes table has no owner column and
/// `push_create_quote` is frozen — QUOTES-AUDIT).
///
/// Sync badge source of truth: the outbox row enqueued in the SAME
/// transaction as the quote (`entityType: 'quote'`, [QuoteService]):
/// `acked` → synced, `failed` → push failed, anything else → queued.
/// TASK SHOP-QUOTE-RETRY: `failed` additionally renders a retry CTA that
/// hands the stranded row back to [SyncCubit.retryFailed] (manualRetry →
/// one push; offline-safe — rows wait as `pending` for the reconnect
/// trigger). While the retry runs the badge reads queued (the row IS
/// pending), and on return it re-derives from the row.

/// SHOP-CLIENT (task 2): `confirmed`/`ordered`/`cancelled` extend the
/// display mapping — UI badge ONLY. The local `quotes.status` column is
/// client-written ('sent') and no quotes pull exists yet, so real rows still
/// resolve through the outbox; these states activate when the server exposes
/// a status column for pull (SERVER-NEEDED in the task report — no Drift
/// schema change was made).
enum QuoteSyncState { queued, synced, failed, confirmed, ordered, cancelled }

QuoteSyncState quoteSyncStateFor(OutboxStatus? status) => switch (status) {
  OutboxStatus.acked => QuoteSyncState.synced,
  OutboxStatus.failed => QuoteSyncState.failed,
  _ => QuoteSyncState.queued,
};

/// CATALOG-UX round 6: the badge copy for a sync state — shared with the
/// history filter chips so the chips and badges never diverge.
String quoteSyncLabel(QuoteSyncState state, AppStrings str) => switch (state) {
  QuoteSyncState.synced => str.shopQuoteReceiptSynced,
  QuoteSyncState.confirmed => str.orderConfirmed,
  QuoteSyncState.failed => str.shopQuoteReceiptFailed,
  QuoteSyncState.cancelled => str.orderCancelled,
  QuoteSyncState.queued => str.shopQuoteReceiptQueued,
  QuoteSyncState.ordered => str.orderOrdered,
};

/// Server-side quote lifecycle values (exact strings proposed in the task
/// report's SERVER-NEEDED entry). Anything else — including the
/// client-written 'sent' — falls back to the outbox-derived [sync] state.
QuoteSyncState quoteSyncStateForQuote({
  required String? status,
  required QuoteSyncState sync,
}) => switch (status) {
  'confirmed' => QuoteSyncState.confirmed,
  'ordered' => QuoteSyncState.ordered,
  'cancelled' => QuoteSyncState.cancelled,
  _ => sync,
};

/// Resolves the outbox state of one local quote. A missing row still maps to
/// queued (drafts never enqueued; the submit flow always does). B11-6: a
/// quote can carry MULTIPLE outbox rows now (create + update ops) — the
/// NEWEST row wins (getSingleOrNull would throw on the second op).
Future<QuoteSyncState> resolveQuoteSyncState(
  AppDatabase db,
  CompanyConfig company,
  String quoteId,
) async {
  final rows =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.equals(quoteId),
          ))
          .get();
  if (rows.isEmpty) return quoteSyncStateFor(null);
  rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return quoteSyncStateFor(rows.first.status);
}

/// TASK 34-P2: batched variant of [resolveQuoteSyncState] for list pages —
/// ONE outbox query for N quotes. Ids absent from the map read as queued
/// (drafts are never enqueued; the submit flow always is).
Future<Map<String, QuoteSyncState>> resolveQuoteSyncStates(
  AppDatabase db,
  CompanyConfig company,
  Iterable<String> quoteIds,
) async {
  final ids = quoteIds.toList();
  if (ids.isEmpty) return const {};
  final rows =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.isIn(ids),
          ))
          .get();
  return {for (final r in rows) r.entityId: quoteSyncStateFor(r.status)};
}

String formatQuoteDate(String dateLabel, int epochMs) {
  String two(int v) => v.toString().padLeft(2, '0');
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  // Numeric + slash separators are locale-neutral (no intl dependency).
  return '$dateLabel: ${d.year}/${two(d.month)}/${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}';
}

/// One loaded receipt row: the quote, its items, and the joined shelf rows.
class QuoteReceiptData {
  final Quote quote;
  final List<QuoteItem> items;
  final Map<String, Product> products;
  final QuoteSyncState syncState;

  const QuoteReceiptData({
    required this.quote,
    required this.items,
    required this.products,
    required this.syncState,
  });

  double get snapshotSum =>
      items.fold(0, (n, i) => n + i.priceSnapshot * i.qty);

  bool get wholesale => isWholesaleTier(
    snapshotSum: snapshotSum,
    totalRetail: quote.totalRetail,
    totalWholesale: quote.totalWholesale,
  );
}

/// Amiri ships as a bundled asset — load ONCE per process (audit #3, same
/// cache pattern as the cart page). PDF output is unchanged.
class QuoteReceiptPage extends StatefulWidget {
  final String quoteId;

  const QuoteReceiptPage({super.key, required this.quoteId});

  @override
  State<QuoteReceiptPage> createState() => _QuoteReceiptPageState();
}

class _QuoteReceiptPageState extends State<QuoteReceiptPage> {
  // CQ-03: future hoisted out of build — theme/locale rebuilds must not
  // re-fire the queries. B11-6: NOT final — the edit sheet re-fires _load().
  late Future<QuoteReceiptData?> _data = _load();

  // TASK SHOP-QUOTE-RETRY: `true` between the tap and the re-derive — the
  // badge is pinned to queued (the row flips to pending inside the cubit).
  // Fresh post-retry truth, resolved from the outbox row once the attempt
  // returns (synced on success / queued while offline / failed again).
  bool _retrying = false;
  QuoteSyncState? _syncOverride;

  Future<QuoteReceiptData?> _load() async {
    // TASK 34-P5: the shelf rows come through the shell-scoped CatalogCubit
    // — the page no longer reaches into the service locator for products.
    // Read BEFORE the first await (no BuildContext across async gaps).
    final shelf = await context.read<CatalogCubit>().allProducts();
    final db = sl<AppDatabase>();
    final company = sl<CompanyConfig>();
    final quote = await sl<QuoteRepository>().byId(widget.quoteId);
    if (quote == null) return null;
    final items = await sl<QuoteItemRepository>().byQuote(quote.id);
    // Receipts reference the LOCAL product id; the shelf join is read-time.
    final products = {for (final p in shelf) p.id: p};
    // SHOP-CLIENT (task 2): a server lifecycle status (confirmed/ordered/
    // cancelled) overrides the outbox badge; 'sent' falls back to it.
    final syncState = quoteSyncStateForQuote(
      status: quote.status,
      sync: await resolveQuoteSyncState(db, company, quote.id),
    );
    return QuoteReceiptData(
      quote: quote,
      items: items,
      products: products,
      syncState: syncState,
    );
  }

  /// Re-renders the printable PDF from the STORED snapshots (not live
  /// prices — prices move, receipts don't). Tier label comes from
  /// [QuoteReceiptData.wholesale]. Round 7: the builder is the SHARED
  /// snapshot helper — the history-row share reuses it verbatim.
  Future<Uint8List?> _buildPdf(QuoteReceiptData data) =>
      buildQuotePdfFromSnapshot(
        quote: data.quote,
        items: data.items,
        products: data.products,
        wholesale: data.wholesale,
        str: context.str,
      );

  /// CATALOG-UX round 8: double-tap guard — the PDF buttons disable into
  /// `_pdfBusy` while a build/share runs, so a second tap never queues a
  /// second file.
  bool _pdfBusy = false;

  Future<void> _previewPdf(QuoteReceiptData data) async {
    if (_pdfBusy) return;
    setState(() => _pdfBusy = true);
    final bytes = await _buildPdf(data);
    if (!mounted) return;
    setState(() => _pdfBusy = false);
    if (bytes == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.str.pdfShareFail)));
      return;
    }
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  /// Round 7: file-writing + the share sheet live in the shared helper.
  /// Round 8: guard + failure feedback (build null OR share-sheet miss).
  Future<void> _sharePdf(QuoteReceiptData data) async {
    if (_pdfBusy) return;
    setState(() => _pdfBusy = true);
    final bytes = await _buildPdf(data);
    if (!mounted) return;
    setState(() => _pdfBusy = false);
    if (bytes == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.str.pdfShareFail)));
      return;
    }
    final ok = await shareQuotePdfFile(bytes, context.str.quoteShareCover);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.str.pdfShareFail)));
    }
  }

  /// TASK SHOP-QUOTE-RETRY: the only exit from a stranded receipt. Delegates
  /// to [SyncCubit.retryFailed] via context (no new cubit, no engine change);
  /// double-tap safe — the button hides itself on the first frame. When the
  /// attempt returns, the badge re-derives from the outbox row.
  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await context.read<SyncCubit>().retryFailed();
    if (!mounted) return;
    final fresh = await resolveQuoteSyncState(
      sl<AppDatabase>(),
      sl<CompanyConfig>(),
      widget.quoteId,
    );
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _syncOverride = fresh;
    });
  }

  /// B11-6: the quote-level edit sheet (update_quote). Reachable ONLY from a
  /// synced, still-'sent' receipt — the server's `quote_not_editable` backstop
  /// stays unreachable from this UI. Save → [QuoteService.updateQuote]
  /// (optimistic local write + one update outbox row) → snackbar + reload.
  Future<void> _openEditSheet(QuoteReceiptData data) async {
    final str = context.str;
    final quote = data.quote;
    final nameCtrl = TextEditingController(text: quote.customerName ?? '');
    final phoneCtrl = TextEditingController(text: quote.customerPhone ?? '');
    final addressCtrl = TextEditingController(text: quote.deliveryAddress ?? '');
    final slotCtrl = TextEditingController(text: quote.deliverySlot ?? '');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          top: AppSpacing.xl,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(str.quoteEditTitle, style: Theme.of(sheetContext).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('quote_edit_name'),
              controller: nameCtrl,
              maxLength: maxDeliveryFieldLength,
              decoration: InputDecoration(labelText: str.quoteCustomerName),
            ),
            TextField(
              key: const Key('quote_edit_phone'),
              controller: phoneCtrl,
              maxLength: maxDeliveryFieldLength,
              decoration: InputDecoration(labelText: str.quoteCustomerPhone),
            ),
            TextField(
              key: const Key('quote_edit_address'),
              controller: addressCtrl,
              maxLength: maxDeliveryFieldLength,
              decoration: InputDecoration(labelText: str.deliveryAddress),
            ),
            TextField(
              key: const Key('quote_edit_slot'),
              controller: slotCtrl,
              maxLength: maxDeliveryFieldLength,
              decoration: InputDecoration(labelText: str.deliverySlot),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              key: const Key('quote_edit_save'),
              onPressed: () => Navigator.of(sheetContext).pop(true),
              icon: const Icon(Icons.check_rounded),
              label: Text(str.quoteEditSave),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    await sl<QuoteService>().updateQuote(
      quoteId: quote.id,
      customerName: nameCtrl.text.trim().isEmpty ? null : nameCtrl.text.trim(),
      customerPhone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
      deliveryAddress: addressCtrl.text.trim().isEmpty
          ? null
          : addressCtrl.text.trim(),
      deliverySlot: slotCtrl.text.trim().isEmpty ? null : slotCtrl.text.trim(),
    );
    // SYNC-LIVE-HARDEN commit 2: the edit path uses the SAME trigger-4
    // debounce as the submit path (quote_page.dart _send) — without this the
    // update_quote row waited for the next UNRELATED trigger.
    if (!mounted) return;
    context.read<SyncCubit>().syncAfterWrite();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.str.quoteEditQueued)));
    setState(() {
      _data = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.shopQuoteReceiptTitle),
      body: FutureBuilder<QuoteReceiptData?>(
        future: _data,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data;
          if (data == null) {
            // Deep link to an unknown/local-absent quote — shop 404 copy +
            // back CTA, same shape as the product detail miss.
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(str.shopNoResults, textAlign: TextAlign.center),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                    child: Text(str.shopNavHome),
                  ),
                ],
              ),
            );
          }
          final syncState = _retrying
              ? QuoteSyncState.queued
              : (_syncOverride ?? data.syncState);
          return _ReceiptBody(
            data: data,
            syncState: syncState,
            onRetry: syncState == QuoteSyncState.failed ? _retry : null,
            // B11-6: the edit path exists ONLY for a synced quote that is
            // still 'sent' server-side — anything else can't be edited.
            onEdit: syncState == QuoteSyncState.synced && data.quote.status == 'sent'
                ? () => _openEditSheet(data)
                : null,
            onPreview: () => _previewPdf(data),
            onShare: () => _sharePdf(data),
          );
        },
      ),
    );
  }
}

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

/// Outbox status chip — colorScheme-only surfaces (hard rule 2).
class QuoteSyncBadge extends StatelessWidget {
  final QuoteSyncState state;

  const QuoteSyncBadge({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    // L10N-FOLLOWUP (2026-10-02): the three lifecycle states use their
    // dedicated badge copy (orderConfirmed / orderOrdered / orderCancelled);
    // only the outbox states keep the receipt labels. Scheme-only
    // containers (hard rule 2).
    final (String label, Color bg, Color fg) = switch (state) {
      QuoteSyncState.synced => (
        str.shopQuoteReceiptSynced,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      QuoteSyncState.confirmed => (
        str.orderConfirmed,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      QuoteSyncState.failed => (
        str.shopQuoteReceiptFailed,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      QuoteSyncState.cancelled => (
        str.orderCancelled,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      QuoteSyncState.queued => (
        str.shopQuoteReceiptQueued,
        scheme.surfaceContainerHighest,
        scheme.onSurface,
      ),
      QuoteSyncState.ordered => (
        str.orderOrdered,
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        // R3: the badge rides unflexed Rows on the receipt + history rows —
        // one bounded line keeps inflated fonts from stretching it.
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
