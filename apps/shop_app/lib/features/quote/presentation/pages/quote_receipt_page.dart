import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/reorder.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/quote/services/quote_share.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/injection.dart';
import '../widgets/quote_receipt_models.dart';

export '../widgets/quote_receipt_models.dart';

part '../widgets/quote_receipt_body.dart';

/// TASK SHOP-RECEIPT (audit option B — client-only): the receipt for one
/// locally persisted quote. Reads ONLY local rows — quotes via
/// [QuoteRepository.byId], items via [QuoteItemRepository.byQuote], product
/// names from the shelf, and the outbox row for the sync badge. No new
/// server surface (the quotes table has no owner column and
/// `push_create_quote` is frozen — QUOTES-AUDIT).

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
    try {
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
    } finally {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      addressCtrl.dispose();
      slotCtrl.dispose();
    }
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
