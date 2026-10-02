import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/shared/domain/pricing.dart';
import 'package:shop_app/features/quote/services/quote_pdf.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Quote cart — add/remove/quantities + **send without payment**.
/// The tier follows the catalog switch (single source: [CatalogCubit]).

/// Amiri ships as a bundled asset — load it ONCE per process (audit #3:
/// every PDF action re-read it). A cached Future dedupes concurrent
/// callers too; PDF output is unchanged.
Future<ByteData>? _amiriFontCache;

Future<ByteData> _amiriFont() =>
    _amiriFontCache ??= rootBundle.load('assets/fonts/Amiri-Regular.ttf');

class QuotePage extends StatefulWidget {
  const QuotePage({super.key});

  @override
  State<QuotePage> createState() => _QuotePageState();
}

class _QuotePageState extends State<QuotePage> {
  bool _sending = false;
  bool _pdfBusy = false;
  String? _error;

  /// Stable client quote id for the current _send attempt cycle (S-15 G7):
  /// minted once, reused across user-visible retries until success (dedupe);
  /// a new id is minted only after a successful submit.
  String? _pendingQuoteId;

  /// T2b: per-line note editing state, keyed by store code. Controllers and
  /// focus nodes live on the PAGE state (not the item widget) so ListView
  /// recycling and cubit rebuilds reuse them — typed text is never lost.
  /// Pruned with the line so a re-added code starts empty after submit-clear.
  final Map<String, TextEditingController> _noteControllers = {};
  final Map<String, FocusNode> _noteFocus = {};
  final Set<String> _noteOpen = {};

  /// Collapses/expands one line's note editor; opening grabs focus post-frame
  /// (the field mounts in the build this setState triggers).
  void _toggleNote(String code) {
    if (!_noteOpen.remove(code)) {
      _noteOpen.add(code);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _noteFocus[code]?.requestFocus();
      });
    }
    setState(() {});
  }

  /// Drops note state for codes no longer in the cart (submit-clear, remove,
  /// vanish-strip). Dispose is post-frame so the dying TextField's unmount
  /// still sees a live controller.
  void _pruneNoteState(List<CartLine> lines) {
    final codes = {for (final l in lines) l.product.code};
    _noteOpen.removeWhere((c) => !codes.contains(c));
    final dead = _noteControllers.keys
        .where((c) => !codes.contains(c))
        .toList(growable: false);
    for (final c in dead) {
      final ctrl = _noteControllers.remove(c)!;
      final focus = _noteFocus.remove(c);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ctrl.dispose();
        focus?.dispose();
      });
    }
  }

  @override
  void dispose() {
    for (final c in _noteControllers.values) {
      c.dispose();
    }
    for (final f in _noteFocus.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Builds the printable PDF from the current cart snapshot (tier-resolved).
  /// Returns null and surfaces [_error] on failure.
  Future<Uint8List?> _buildPdf(CartCubit cart, bool wholesale) async {
    setState(() {
      _pdfBusy = true;
      _error = null;
    });
    try {
      final str = context.str;
      final strategy = wholesale ? WholesaleStrategy() : RetailStrategy();
      final fontBytes = await _amiriFont();
      // SHOP-CLIENT: the applied coupon + in-memory delivery draft ride the
      // preview (display-only — the submit payload stays untouched).
      return await buildQuotePdf(
        fontBytes: fontBytes,
        str: str,
        lines: [
          for (final l in cart.state.lines)
            QuotePdfLine(
              code: l.product.code,
              name: str.productName(l.product.nameAr, l.product.nameEn),
              qty: l.qty,
              unitPrice: strategy.price(l.product),
              note: l.note,
            ),
        ],
        wholesale: wholesale,
        issuedAt: DateTime.now(),
        couponCode: cart.state.coupon?.code,
        discount: cart.state.discount(strategy),
        deliveryAddress: cart.state.deliveryAddress,
        deliverySlotNote: cart.state.deliverySlotNote,
        deliveryFee: cart.state.deliveryFee,
      );
    } catch (e, s) {
      if (mounted) setState(() => _error = appErrorMessage(e, stack: s));
      return null;
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  Future<void> _previewPdf(CartCubit cart, bool wholesale) async {
    final bytes = await _buildPdf(cart, wholesale);
    if (bytes == null || !mounted) return;
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  /// Shares the quote PDF via the system share sheet (WhatsApp included).
  /// share_plus v13 needs a real file on disk — bytes go to the temp dir
  /// first; the cover text rides along in [ShareParams].
  Future<void> _sharePdf(CartCubit cart, bool wholesale) async {
    final bytes = await _buildPdf(cart, wholesale);
    if (bytes == null || !mounted) return;
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/quote-$stamp.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          text: context.str.quoteShareCover,
        ),
      );
    } catch (e, s) {
      if (mounted) setState(() => _error = appErrorMessage(e, stack: s));
    }
  }

  Future<void> _send(CartCubit cart, bool wholesale) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // TASK 33-S2: snapshot the outbox BEFORE the local write — a fresh row
      // is always "pending" (push is debounced 2s), so reading pending after
      // the write would make queued/sent meaningless. Pre-write pending>0
      // means this quote joins a queue that has not drained; offline means
      // nothing will move until reconnect. Either way: no "sent" promise.
      final drainedBefore = (await sl<OutboxService>().pendingCount()) == 0;
      // S-15 G7: stable id across retries — same id until success (dedupe).
      // TASK 34-P5: the submit goes through the cart cubit (the page never
      // touches sl<QuoteService> directly).
      _pendingQuoteId ??= const Uuid().v4();
      final quoteId = await cart.submitQuote(
        wholesale: wholesale,
        quoteId: _pendingQuoteId,
      );
      // Success closes the attempt cycle — the next send mints a fresh id.
      _pendingQuoteId = null;
      cart.clear();
      if (!mounted) return;
      // Trigger 4 (§3): debounced push 2s after the local write.
      final sync = context.read<SyncCubit>();
      sync.syncAfterWrite();
      if (!mounted) return;
      final queued = !sync.state.online || !drainedBefore;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            queued ? context.str.quoteSentQueued : context.str.quoteSent,
          ),
          // TASK SHOP-RECEIPT: success handoff — the local quote id opens the
          // receipt (/home/quotes/:id). Submit flow itself is unchanged.
          action: SnackBarAction(
            label: context.str.shopQuoteReceiptTitle,
            onPressed: () => context.push('/home/quotes/$quoteId'),
          ),
        ),
      );
    } on QuoteVanishedException catch (e) {
      // S-15 G5: auto-strip vanished codes, NO submit — the cart keeps the
      // rest and the message names the stripped codes for review.
      for (final code in e.codes) {
        cart.remove(code);
      }
      if (!mounted) return;
      setState(
        () => _error = context.str.quoteStrippedVanished(e.codes.join(', ')),
      );
    } on QuoteSoftDeletedException catch (e) {
      // S-15 G4: soft-deleted lines block the whole submit — cart retained.
      if (!mounted) return;
      setState(
        () => _error = context.str.quoteBlockedDeleted(e.codes.join(', ')),
      );
    } on QuoteFloorException catch (e) {
      // S-15: minQty/qtyMultiple floors block — each line names code + floor.
      if (!mounted) return;
      final msg = e.violations
          .map((v) => context.str.quoteFloor(v.code, v.minQty, v.qtyMultiple))
          .join('\n');
      setState(() => _error = msg);
    } catch (e, s) {
      if (!mounted) return;
      setState(() => _error = appErrorMessage(e, stack: s));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final wholesale = context.select<CatalogCubit, bool>(
      (c) => c.state.wholesale,
    );
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.quoteTitle,
        actions: [
          BlocBuilder<CartCubit, CartState>(
            builder: (context, cart) {
              final cubit = context.read<CartCubit>();
              final disabled = cart.lines.isEmpty || _pdfBusy;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: str.pdfPreview,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: disabled
                        ? null
                        : () => _previewPdf(cubit, wholesale),
                  ),
                  IconButton(
                    tooltip: str.pdfShare,
                    icon: const Icon(Icons.share_outlined),
                    onPressed: disabled
                        ? null
                        : () => _sharePdf(cubit, wholesale),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<CartCubit, CartState>(
        builder: (context, cart) {
          final cubit = context.read<CartCubit>();
          _pruneNoteState(cart.lines);
          if (cart.lines.isEmpty) {
            // S-15 G5: a vanish-strip may empty the cart — the stripped-codes
            // message must stay visible above the empty state.
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null)
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: tt.bodySmall?.copyWith(color: scheme.error),
                      ),
                    if (_error != null) const SizedBox(height: AppSpacing.sm),
                    Text(
                      str.quoteEmpty,
                      textAlign: TextAlign.center,
                      style: tt.bodyLarge,
                    ),
                  ],
                ),
              ),
            );
          }
          final strategy = wholesale ? WholesaleStrategy() : RetailStrategy();
          return Column(
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    _error!,
                    style: tt.bodySmall?.copyWith(color: scheme.error),
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  itemCount: cart.lines.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) =>
                      _line(context, cubit, cart.lines[i], strategy),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: GlassCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(str.total, style: tt.titleMedium),
                          const SizedBox(width: AppSpacing.sm),
                          // TASK 34-S4: the active tier rides beside the total —
                          // a price without its tier is ambiguous. It follows
                          // the catalog switch (the context.select above is the
                          // single source); flipping it there reprices and
                          // relabels this chip together.
                          Chip(
                            label: Text(wholesale ? str.wholesale : str.retail),
                            visualDensity: VisualDensity.compact,
                            labelStyle: tt.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            backgroundColor: scheme.surfaceContainerHighest
                                .withValues(alpha: 0.6),
                          ),
                          const Spacer(),
                          // SHOP-CLIENT: display-only payable = subtotal −
                          // coupon discount + delivery fee (equals the plain
                          // total when neither is set).
                          Text(
                            '${formatEgp(cart.payable(strategy))} ${str.egp}',
                            style: tt.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      // SHOP-CLIENT task 1: the applied coupon row — the CODE
                      // is the label (data, not a string literal); tapping the
                      // X reverts the display total to the plain subtotal.
                      // Application goes through CartCubit.applyCoupon (no
                      // entry field yet — the dedicated str.couponCode label
                      // already exists for it).
                      if (cart.coupon != null && cart.discount(strategy) > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  cart.coupon!.code,
                                  style: tt.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '-${formatEgp(cart.discount(strategy))} ${str.egp}',
                                style: tt.titleSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: str.remove,
                                icon: const Icon(Icons.cancel_outlined),
                                onPressed: () => cubit.clearCoupon(),
                              ),
                            ],
                          ),
                        ),
                      // SHOP-CLIENT task 3: the delivery fee shows beside the
                      // payable (data-only — the amount is the information).
                      if (cart.deliveryFee != null && cart.deliveryFee! > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Row(
                            children: [
                              const Spacer(),
                              Text(
                                '+${formatEgp(cart.deliveryFee!)} ${str.egp}',
                                style: tt.titleSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _sending
                              ? null
                              : () => _send(cubit, wholesale),
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                          label: Text(str.quoteSend),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _line(
    BuildContext context,
    CartCubit cubit,
    CartLine l,
    PriceStrategy strategy,
  ) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final p = l.product;
    final price = strategy.price(p);
    final code = p.code;
    // T2b: controller/focus are page-owned, seeded ONCE per code — rebuilds
    // and list recycling reuse them, so the field keeps its text.
    final noteCtrl = _noteControllers.putIfAbsent(
      code,
      () => TextEditingController(text: l.note ?? ''),
    );
    final noteFocus = _noteFocus.putIfAbsent(code, FocusNode.new);
    final note = l.note;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.productName(p.nameAr, p.nameEn),
                      style: tt.titleSmall,
                    ),
                    Text(
                      '#${p.code} • ${formatEgp(price)} ${str.egp}',
                      style: tt.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: str.remove,
                icon: const Icon(Icons.remove_circle_outline_rounded),
                onPressed: () => cubit.setQty(p.code, l.qty - 1),
              ),
              Text('${l.qty}', style: tt.titleMedium),
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () => cubit.setQty(p.code, l.qty + 1),
              ),
              IconButton(
                tooltip: str.remove,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => cubit.remove(p.code),
              ),
            ],
          ),
          // T2b: per-line note — open editor, collapsed preview, or affordance.
          if (_noteOpen.contains(code))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: TextField(
                controller: noteCtrl,
                focusNode: noteFocus,
                maxLength: CartLine.maxNoteLength,
                maxLines: 2,
                textInputAction: TextInputAction.done,
                onChanged: (v) => cubit.setNote(code, v.isEmpty ? null : v),
                decoration: InputDecoration(
                  hintText: str.cartNoteHint,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            )
          else if (note != null && note.isNotEmpty)
            InkWell(
              onTap: () => _toggleNote(code),
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: TextButton.icon(
                onPressed: () => _toggleNote(code),
                icon: const Icon(Icons.sticky_note_2_outlined),
                label: Text(str.cartAddNote),
              ),
            ),
        ],
      ),
    );
  }
}
