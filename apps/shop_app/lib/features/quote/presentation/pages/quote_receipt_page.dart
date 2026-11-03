import 'dart:async';
import 'dart:math' as math;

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
import 'package:shop_app/data/repositories/repository_contracts.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/reorder.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/quote/services/quote_share.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';
import 'package:shop_app/shared/widgets/shop_price_text.dart';
import '../widgets/quote_receipt_models.dart';

export '../widgets/quote_receipt_models.dart';

part '../widgets/quote_receipt_body.dart';

/// SHOP-W4B5 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// TASK SHOP-RECEIPT (audit option B  client-only): the receipt for one
/// locally persisted quote. Reads ONLY local rows  quotes via
/// [QuoteRepository.byId], items via [QuoteItemRepository.byQuote], product
/// names from the shelf, and the outbox row for the sync badge. No new
/// server surface (the quotes table has no owner column and
/// `push_create_quote` is frozen  QUOTES-AUDIT).

/// Amiri ships as a bundled asset  load ONCE per process (audit #3, same
/// cache pattern as the cart page). PDF output is unchanged.
///
/// B4b-2: optional constructor injection seam (house ScanPage/scannerBuilder
/// precedent)  production resolves everything via GetIt; tests inject
/// fakes. Repository params are typed to the B4a contracts where they exist.
class QuoteReceiptPage extends StatefulWidget {
  final String quoteId;
  final QuoteRepositoryContract? quoteRepository;
  final QuoteItemRepositoryContract? quoteItemRepository;
  final QuoteService? quoteService;
  final AppDatabase? database;
  final CompanyConfig? companyConfig;

  /// IMP-5d (catalog<->quote decoupling): an injected shelf loader wins;
  /// null = today's shell-scoped `CatalogCubit.allProducts()` read
  /// (production default, byte-identical).
  final Future<List<Product>> Function()? shelfLoader;

  const QuoteReceiptPage({
    super.key,
    required this.quoteId,
    this.quoteRepository,
    this.quoteItemRepository,
    this.quoteService,
    this.database,
    this.companyConfig,
    this.shelfLoader,
  });

  @override
  State<QuoteReceiptPage> createState() => _QuoteReceiptPageState();
}

class _QuoteReceiptPageState extends State<QuoteReceiptPage> {
  // CQ-03: future hoisted out of build  theme/locale rebuilds must not
  // re-fire the queries. B11-6: NOT final  the edit sheet re-fires _load().
  late Future<QuoteReceiptData?> _data = _load();

  // TASK SHOP-QUOTE-RETRY: `true` between the tap and the re-derive  the
  // badge is pinned to queued (the row flips to pending inside the cubit).
  // Fresh post-retry truth, resolved from the outbox row once the attempt
  // returns (synced on success / queued while offline / failed again).
  bool _retrying = false;
  QuoteSyncState? _syncOverride;

  // B4b-2: service edges  a constructor-passed instance ALWAYS wins
  // (test fakes), otherwise resolve via GetIt (production).
  QuoteRepositoryContract get _quoteRepo =>
      widget.quoteRepository ?? sl<QuoteRepository>();
  QuoteItemRepositoryContract get _quoteItemRepo =>
      widget.quoteItemRepository ?? sl<QuoteItemRepository>();
  QuoteService get _quoteService => widget.quoteService ?? sl<QuoteService>();
  AppDatabase get _database => widget.database ?? sl<AppDatabase>();
  CompanyConfig get _company => widget.companyConfig ?? sl<CompanyConfig>();

  Future<QuoteReceiptData?> _load() async {
    // TASK 34-P5: the shelf rows come through the shell-scoped CatalogCubit
    //  the page no longer reaches into the service locator for products.
    // IMP-5d: an injected loader wins; null = the cubit read. Read BEFORE
    // the first await (no BuildContext across async gaps).
    final readShelf =
        widget.shelfLoader ?? context.read<CatalogCubit>().allProducts;
    final shelf = await readShelf();
    final db = _database;
    final company = _company;
    final quote = await _quoteRepo.byId(widget.quoteId);
    if (quote == null) return null;
    final items = await _quoteItemRepo.byQuote(quote.id);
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
  /// prices  prices move, receipts don't). Tier label comes from
  /// [QuoteReceiptData.wholesale], mixed-aware (E4-PERLINE). Round 7: the
  /// builder is the SHARED snapshot helper  the history-row share reuses
  /// it verbatim.
  Future<Uint8List?> _buildPdf(QuoteReceiptData data) =>
      buildQuotePdfFromSnapshot(
        quote: data.quote,
        items: data.items,
        products: data.products,
        wholesale: data.wholesale,
        mixed: data.tierMixed,
        str: context.str,
      );

  /// CATALOG-UX round 8: double-tap guard  the PDF buttons disable into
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
    // Q-FIX-8: the preview sheet itself can throw (plugin absent/failed) —
    // mirror the share path's failure feedback instead of an unhandled zone
    // error. The busy flag above is already reset.
    try {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.str.pdfShareFail)));
      }
    }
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
  /// double-tap safe  the button hides itself on the first frame. When the
  /// attempt returns, the badge re-derives from the outbox row.
  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await context.read<SyncCubit>().retryFailed();
      if (!mounted) return;
      final fresh = await resolveQuoteSyncState(
        _database,
        _company,
        widget.quoteId,
      );
      if (!mounted) return;
      _syncOverride = fresh;
    } catch (e, s) {
      // Q-FIX-7: a failed attempt surfaces the house generic error line
      // (no new strings  l10n frozen); _syncOverride stays unset so the
      // badge keeps the outbox row's own truth.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(appErrorMessage(e, stack: s))));
      }
    } finally {
      // Q-FIX-7: `_retrying` ALWAYS resets  success, failure and the
      // mounted-skips all land here (a throw used to strand the flag true
      // and permanently hide the retry button).
      if (mounted) {
        setState(() => _retrying = false);
      }
    }
  }

  /// B11-6: the quote-level edit sheet (update_quote). Reachable ONLY from a
  /// synced, still-'sent' receipt  the server's `quote_not_editable` backstop
  /// stays unreachable from this UI. Save → [QuoteService.updateQuote]
  /// (optimistic local write + one update outbox row) → snackbar + reload.
  Future<void> _openEditSheet(QuoteReceiptData data) async {
    final quote = data.quote;
    final saved = await showModalBottomSheet<_QuoteEditResult>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _QuoteEditSheet(
        initialName: quote.customerName ?? '',
        initialPhone: quote.customerPhone ?? '',
        initialAddress: quote.deliveryAddress ?? '',
        initialSlot: quote.deliverySlot ?? '',
      ),
    );
    if (saved == null || !mounted) return;
    try {
      await _quoteService.updateQuote(
        quoteId: quote.id,
        customerName: saved.name.trim().isEmpty ? null : saved.name.trim(),
        customerPhone: saved.phone.trim().isEmpty ? null : saved.phone.trim(),
        deliveryAddress: saved.address.trim().isEmpty
            ? null
            : saved.address.trim(),
        deliverySlot: saved.slot.trim().isEmpty ? null : saved.slot.trim(),
      );
    } catch (e, s) {
      // Q-FIX-6: the update is transactional  a throw wrote NOTHING, so the
      // quote row (and its edit CTA) is intact for a retry; the failure
      // surfaces via the house generic error line instead of an unhandled
      // zone error (no new strings  l10n frozen). The queued snackbar +
      // reload below stay success-only.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(appErrorMessage(e, stack: s))));
      }
      return;
    }
    // SYNC-LIVE-HARDEN commit 2: the edit path uses the SAME trigger-4
    // debounce as the submit path (quote_page.dart _send)  without this the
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
      appBar: AdawyAppBar(
        title: str.shopQuoteReceiptTitle,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
      ),
      body: FutureBuilder<QuoteReceiptData?>(
        future: _data,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const AdawyLoadingView();
          }
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(str.commonErrorTitle),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () => setState(() => _data = _load()),
                    child: Text(str.commonRetry),
                  ),
                ],
              ),
            );
          }
          final data = snap.data;
          if (data == null) {
            // Deep link to an unknown/local-absent quote  shop 404 copy +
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
          return AdawyContentWidth(
            child: SizedBox(
              width: double.infinity,
              child: _ReceiptBody(
                data: data,
                syncState: syncState,
                onRetry: syncState == QuoteSyncState.failed ? _retry : null,
                // B11-6: the edit path exists ONLY for a synced quote that is
                // still 'sent' server-side  anything else can't be edited.
                onEdit:
                    syncState == QuoteSyncState.synced &&
                        data.quote.status == 'sent'
                    ? () => _openEditSheet(data)
                    : null,
                onPreview: () => _previewPdf(data),
                onShare: () => _sharePdf(data),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// B1-C3: the edit sheet's result  the four RAW controller texts (untrimmed);
/// the opening method applies the trim/blank->null mapping after the pop.
class _QuoteEditResult {
  final String name;
  final String phone;
  final String address;
  final String slot;

  const _QuoteEditResult(this.name, this.phone, this.address, this.slot);
}

/// B1-C3: the controllers are owned HERE so Flutter disposes them AFTER the
/// route fully unmounts (end of the exit animation)  the outer method no
/// longer disposes while the exiting TextFields are still mounted.
class _QuoteEditSheet extends StatefulWidget {
  final String initialName;
  final String initialPhone;
  final String initialAddress;
  final String initialSlot;

  const _QuoteEditSheet({
    required this.initialName,
    required this.initialPhone,
    required this.initialAddress,
    required this.initialSlot,
  });

  @override
  State<_QuoteEditSheet> createState() => _QuoteEditSheetState();
}

class _QuoteEditSheetState extends State<_QuoteEditSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _slotCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
    _addressCtrl = TextEditingController(text: widget.initialAddress);
    _slotCtrl = TextEditingController(text: widget.initialSlot);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _slotCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.xl,
        // SAFE-2 (SAFE-1 audit 2026-10-15): gesture-nav inset — see docs ledger.
        bottom:
            math.max(
              MediaQuery.of(context).viewInsets.bottom,
              MediaQuery.paddingOf(context).bottom,
            ) +
            AppSpacing.xl,
      ),
      child: SingleChildScrollView(
        // UXD2 (SH-5): @2.0 + keyboard the 4-field sheet's static Column
        // clipped (audit static-clip risk)  the sheet now scrolls; at 1.0
        // everything fits so the scroll view is inert.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              str.quoteEditTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('quote_edit_name'),
              controller: _nameCtrl,
              maxLength: maxDeliveryFieldLength,
              // UXD2 (SH-5): keyboard flow  next/done chain, the last
              // field's done submits (same pop path as the save button).
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: str.quoteCustomerName),
            ),
            TextField(
              key: const Key('quote_edit_phone'),
              controller: _phoneCtrl,
              maxLength: maxDeliveryFieldLength,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: str.quoteCustomerPhone),
            ),
            TextField(
              key: const Key('quote_edit_address'),
              controller: _addressCtrl,
              maxLength: maxDeliveryFieldLength,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: str.deliveryAddress),
            ),
            TextField(
              key: const Key('quote_edit_slot'),
              controller: _slotCtrl,
              maxLength: maxDeliveryFieldLength,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(labelText: str.deliverySlot),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              key: const Key('quote_edit_save'),
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(str.quoteEditSave),
            ),
          ],
        ),
      ),
    );
  }

  // UXD2 (SH-5): the single save path  the button and the last field's
  // done action both pop with the same result object (behavior identical
  // to the previous inline closure).
  void _save() {
    Navigator.of(context).pop(
      _QuoteEditResult(
        _nameCtrl.text,
        _phoneCtrl.text,
        _addressCtrl.text,
        _slotCtrl.text,
      ),
    );
  }
}
