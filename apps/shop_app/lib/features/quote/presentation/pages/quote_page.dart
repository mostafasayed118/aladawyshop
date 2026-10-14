import 'dart:async';
import 'dart:convert';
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
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/repository_contracts.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';
import 'package:shop_app/features/quote/services/quote_pdf.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/features/quote/services/quote_submit_sync.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

part '../widgets/quote_app_bar_actions.dart';
part '../widgets/quote_empty_state.dart';
part '../widgets/quote_footer.dart';
part '../widgets/quote_pdf_helpers.dart';

/// SHOP-W4B3 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// Quote cart  add/remove/quantities + **send without payment**.
/// The tier follows the catalog switch (single source: [CatalogCubit]).
///
/// B4b-3: optional constructor injection seam (house ScanPage/scannerBuilder
/// precedent)  production resolves everything via GetIt; tests inject
/// fakes. Repository params are typed to the B4a contracts where they exist.
class QuotePage extends StatefulWidget {
  final QuoteRepositoryContract? quoteRepository;
  final OutboxService? outboxService;

  /// UNFREEZE-1 seam (sync-trigger uncoupling, shelfLoader precedent):
  /// null (production) reads the ambient [SyncCubit]; a test double
  /// bypasses the provider tree and records trigger-4 fires.
  final SyncCubit? syncCubit;

  const QuotePage({
    super.key,
    this.quoteRepository,
    this.outboxService,
    this.syncCubit,
  });

  @override
  State<QuotePage> createState() => _QuotePageState();
}

class _QuotePageState extends State<QuotePage> {
  // B4b-3: service edges  a constructor-passed instance ALWAYS wins
  // (test fakes), otherwise resolve via GetIt (production).
  QuoteRepositoryContract get _quoteRepo =>
      widget.quoteRepository ?? sl<QuoteRepository>();
  OutboxService get _outbox => widget.outboxService ?? sl<OutboxService>();

  bool _sending = false;
  bool _pdfBusy = false;
  String? _error;

  /// SHOP-CLOSE-LOOP: coupon entry + delivery draft entry. The controllers
  /// live on the PAGE state (one per process, like the note maps); the
  /// delivery texts seed once from the cart state (restore may have
  /// resurrected a draft before the page opened) and stay the input source
  /// afterwards  every change mirrors into the cubit via `_setDelivery`.
  final TextEditingController _couponCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _slotCtrl = TextEditingController();

  /// B10-1: optional customer identity  page-owned like the delivery
  /// draft, read at _send time. B11-1: every keystroke ALSO mirrors into
  /// the cubit (the quote-draft save) via `_setCustomer`.
  final TextEditingController _customerNameCtrl = TextEditingController();
  final TextEditingController _customerPhoneCtrl = TextEditingController();

  /// B11-7: recent-customer suggestions  distinct names off the local
  /// quote history, newest first, loaded once per page mount.
  final FocusNode _customerNameFocus = FocusNode();
  List<String> _recentCustomers = const [];

  /// Last apply failed against the catalog  the field shows the invalid
  /// line until a successful apply (or an applied coupon) supersedes it.
  bool _couponRejected = false;

  @override
  void initState() {
    super.initState();
    final cart = context.read<CartCubit>().state;
    _addressCtrl.text = cart.deliveryAddress ?? '';
    _slotCtrl.text = cart.deliverySlotNote ?? '';
    // B11-1: customer identity hydrates the same way (restore may have
    // resurrected a persisted quote draft before the page opened).
    _customerNameCtrl.text = cart.customerName ?? '';
    _customerPhoneCtrl.text = cart.customerPhone ?? '';
    unawaited(_loadRecentCustomers());
  }

  /// B11-7: distinct customer names off the local history. Silent on any
  /// failure  suggestions are a convenience, never a blocking surface.
  Future<void> _loadRecentCustomers() async {
    try {
      final names = await _quoteRepo.distinctCustomerNames();
      if (!mounted) return;
      setState(() => _recentCustomers = names);
    } catch (_) {
      // offline/early-shutdown  the field just has no suggestions.
    }
  }

  /// Stable client quote id for the current _send attempt cycle (S-15 G7):
  /// minted once, reused across user-visible retries until success (dedupe);
  /// a new id is minted only after a successful submit.
  String? _pendingQuoteId;

  /// T2b: per-line note editing state, keyed by store code. Controllers and
  /// focus nodes live on the PAGE state (not the item widget) so ListView
  /// recycling and cubit rebuilds reuse them  typed text is never lost.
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
    _couponCtrl.dispose();
    _addressCtrl.dispose();
    _slotCtrl.dispose();
    _customerNameFocus.dispose();
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    super.dispose();
  }

  /// SHOP-CLOSE-LOOP: applies the typed code through the cubit's SERVER
  /// catalog seam. A typed [CouponFailure] flips the field to its invalid
  /// line (str.couponInvalid  the field owns the copy); success clears the
  /// entry (the applied-code row below becomes the label) and drops the
  /// invalid state.
  Future<void> _applyCoupon(CartCubit cubit, String code) async {
    // Q-FIX-16: mirror of the cubit's in-flight gate — a submit that races
    // the gate (same-frame repeat) is a full no-op, it must not run the
    // success path below and clear the field mid-flight.
    if (cubit.applyingCoupon) return;
    // Q-FIX-16: this rebuild is what repaints the field's `enabled` flag
    // (the cubit's gate makes repeated taps no-ops; the footer reads
    // `cubit.applyingCoupon` on the next frame).
    setState(() {});
    try {
      await cubit.applyCoupon(code);
    } on CouponFailure {
      if (!mounted) return;
      setState(() => _couponRejected = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _couponRejected = false;
      _couponCtrl.clear();
    });
  }

  /// SHOP-CLOSE-LOOP: mirrors BOTH delivery texts into the cubit on every
  /// keystroke (setDelivery replaces the whole draft  passing the sibling
  /// prevents one field from clearing the other). The fee rides through
  /// unchanged; nothing here ever sets one (no fee schedule exists).
  void _setDelivery(CartCubit cubit) {
    final address = _addressCtrl.text;
    final slot = _slotCtrl.text;
    cubit.setDelivery(
      address: address.isEmpty ? null : address,
      slotNote: slot.isEmpty ? null : slot,
      fee: cubit.state.deliveryFee,
    );
  }

  /// B11-1: mirrors BOTH customer texts into the cubit on every keystroke
  /// (same sibling pattern as [_setDelivery])  that's what rides the
  /// debounced quote-draft save now.
  void _setCustomer(CartCubit cubit) {
    final name = _customerNameCtrl.text;
    final phone = _customerPhoneCtrl.text;
    cubit.setCustomer(
      name: name.isEmpty ? null : name,
      phone: phone.isEmpty ? null : phone,
    );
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
      // E4-PERLINE: the PDF prices each line at ITS tier (stamp wins —
      // same resolution the page rows use) and labels the header tier line
      // tierMixed when the resolved tiers disagree.
      final mixed = quoteLinesMixed(cart.state, strategy);
      // SHOP-CLOSE-LOOP: the applied coupon + delivery draft ride the
      // preview; the submit payload now carries the coupon CODE + the
      // delivery texts (the discount itself stays server-computed).
      return await buildQuotePdf(
        fontBytes: fontBytes,
        str: str,
        lines: [
          for (final l in cart.state.lines)
            QuotePdfLine(
              code: l.product.code,
              name: str.productName(l.product.nameAr, l.product.nameEn),
              qty: l.qty,
              unitPrice: (l.tier ?? (strategy is WholesaleStrategy
                          ? QuoteTier.wholesale
                          : QuoteTier.retail)) ==
                      QuoteTier.wholesale
                  ? WholesaleStrategy().price(l.product)
                  : RetailStrategy().price(l.product),
              note: l.note,
            ),
        ],
        wholesale: wholesale,
        mixed: mixed,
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
    // Q-FIX-8: the preview sheet itself can throw (plugin absent/failed) —
    // the pdfShareFail snackbar mirrors the receipt's share-path feedback
    // instead of an unhandled zone error.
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

  /// Shares the quote PDF via the system share sheet (WhatsApp included).
  /// share_plus v13 needs a real file on disk  bytes go to the temp dir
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
      // TASK 33-S2: snapshot the outbox BEFORE the local write  a fresh row
      // is always "pending" (push is debounced 2s), so reading pending after
      // the write would make queued/sent meaningless. Pre-write pending>0
      // means this quote joins a queue that has not drained; offline means
      // nothing will move until reconnect. Either way: no "sent" promise.
      final drainedBefore = (await _outbox.pendingCount()) == 0;
      // S-15 G7: stable id across retries  same id until success (dedupe).
      // TASK 34-P5: the submit goes through the cart cubit (the page never
      // touches sl<QuoteService> directly).
      _pendingQuoteId ??= const Uuid().v4();
      final quoteId = await cart.submitQuote(
        wholesale: wholesale,
        quoteId: _pendingQuoteId,
        // B10-1: optional customer identity  trimmed + null-when-blank.
        customerName: _blankNull(_customerNameCtrl.text),
        customerPhone: _blankNull(_customerPhoneCtrl.text),
      );
      // Success closes the attempt cycle  the next send mints a fresh id.
      _pendingQuoteId = null;
      cart.clear();
      _clearEntryFields();
      // R3: success beat  fires ONLY on the success path above (every
      // failure branch returns before this line).
      AdawyHaptics.success();
      if (!mounted) return;
      // Trigger 4 (§3): debounced push 2s after the local write
      // (UNFREEZE-1 shared seam: the helper fires + resolves queued; an
      // injected double bypasses the provider tree, null keeps the read).
      final sync = widget.syncCubit ?? context.read<SyncCubit>();
      final queued = triggerPostWriteSync(
        sync: sync,
        drainedBefore: drainedBefore,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            queued ? context.str.quoteSentQueued : context.str.quoteSent,
          ),
          // TASK SHOP-RECEIPT: success handoff  the local quote id opens the
          // receipt (/home/quotes/:id). Submit flow itself is unchanged.
          action: SnackBarAction(
            label: context.str.shopQuoteReceiptTitle,
            onPressed: () => context.push('/home/quotes/$quoteId'),
          ),
        ),
      );
    } on QuoteVanishedException catch (e) {
      // S-15 G5: auto-strip vanished codes, NO submit  the cart keeps the
      // rest and the message names the stripped codes for review.
      for (final code in e.codes) {
        cart.remove(code);
      }
      if (!mounted) return;
      setState(
        () => _error = context.str.quoteStrippedVanished(e.codes.join(', ')),
      );
    } on QuoteSoftDeletedException catch (e) {
      // S-15 G4: soft-deleted lines block the whole submit  cart retained.
      if (!mounted) return;
      setState(
        () => _error = context.str.quoteBlockedDeleted(e.codes.join(', ')),
      );
    } on QuoteFloorException catch (e) {
      // S-15: minQty/qtyMultiple floors block  each line names code + floor.
      if (!mounted) return;
      final msg = e.violations
          .map((v) => context.str.quoteFloor(v.code, v.minQty, v.qtyMultiple))
          .join('\n');
      setState(() => _error = msg);
    } on QuoteDeliveryException catch (e) {
      // SHOP-CLOSE-LOOP: the 280 caps are mirrored client-side  an
      // oversized draft blocks the submit naming each offending field.
      if (!mounted) return;
      final msg = e.fields
          .map(
            (f) => context.str.deliveryTooLong(
              f == QuoteDeliveryField.address
                  ? context.str.deliveryAddress
                  : context.str.deliverySlot,
            ),
          )
          .join('\n');
      setState(() => _error = msg);
    } catch (e, s) {
      if (!mounted) return;
      setState(() => _error = appErrorMessage(e, stack: s));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// B11-1: the entry controllers reset WITH the cubit's clear()  the draft
  /// store row is gone, so the visible texts must not linger (they would
  /// re-persist stale values on the next keystroke via the mirror methods).
  void _clearEntryFields() {
    _couponRejected = false;
    _couponCtrl.clear();
    _addressCtrl.clear();
    _slotCtrl.clear();
    _customerNameCtrl.clear();
    _customerPhoneCtrl.clear();
  }

  /// CATALOG-UX round 5 / S-11 (revived): clear-all with a one-tap undo —
  /// the pre-clear lines come straight back via addQty (their quantities
  /// already satisfied the floors when they were set). The undo re-add rides
  /// the debounced draft save, so persistence converges on its own.
  void _clearAllWithUndo(CartCubit cart) {
    final snapshot = [...cart.state.lines];
    cart.clear();
    _clearEntryFields();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.str.cartCleared),
        action: SnackBarAction(
          label: context.str.undo,
          onPressed: () {
            for (final l in snapshot) {
              cart.addQty(l.product, l.qty);
              // CATALOG-UX round 8: addQty can't carry the note  restore
              // it explicitly or the undo silently loses it.
              if (l.note != null) cart.setNote(l.product.code, l.note);
            }
          },
        ),
      ),
    );
  }

  /// CATALOG-UX round 8: single-line delete with the SAME one-tap undo as
  /// the S-11 clear-all  a mis-tap on the row's trash icon is recoverable.
  void _removeLineWithUndo(CartCubit cart, CartLine l) {
    cart.remove(l.product.code);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.str.quoteLineRemoved(
            context.str.productName(l.product.nameAr, l.product.nameEn),
          ),
        ),
        action: SnackBarAction(
          label: context.str.undo,
          onPressed: () {
            cart.addQty(l.product, l.qty);
            if (l.note != null) cart.setNote(l.product.code, l.note);
          },
        ),
      ),
    );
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
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        actions: [
          _QuoteAppBarActions(
            pdfBusy: _pdfBusy,
            wholesale: wholesale,
            onClearAll: _clearAllWithUndo,
            onPreviewPdf: _previewPdf,
            onSharePdf: _sharePdf,
          ),
        ],
      ),
      // Q-AUD-19: the note-state pruning side-effect moved OUT of the
      // builder (build must not mutate State)  the listener fires on the
      // SAME events (every cart emit), receives the SAME new lines, and
      // keeps the post-frame disposal discipline; pruning is idempotent,
      // so the per-rebuild calls it replaces were no-ops.
      body: BlocListener<CartCubit, CartState>(
        listener: (context, cart) => _pruneNoteState(cart.lines),
        child: BlocBuilder<CartCubit, CartState>(
          builder: (context, cart) {
            final cubit = context.read<CartCubit>();
            if (cart.lines.isEmpty) {
              // S-15 G5: a vanish-strip may empty the cart  the stripped-codes
              // message must stay visible above the empty state.
              return _QuoteEmptyState(error: _error);
            }
            final strategy = wholesale
                ? WholesaleStrategy()
                : RetailStrategy();
            // 2026-10-06 device fix: with the on-screen keyboard up the body
            // shrinks to ~433px on a 360dp phone, where the coupon/delivery/
            // totals footer no longer fits under the list  the Column overflowed
            // (yellow-stripes assertion). Page-level scroll keeps the footer
            // reachable (standard form-page behavior); the row list itself
            // never scrolls (shrinkWrap + NeverScrollable physics).
            return AdawyContentWidth(
              child: SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: Text(
                            _error!,
                            style: tt.bodySmall?.copyWith(color: scheme.error),
                          ),
                        ),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        itemCount: cart.lines.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) =>
                            _line(context, cubit, cart.lines[i], strategy),
                      ),
                      _QuoteFooter(
                        cart: cart,
                        cubit: cubit,
                        strategy: strategy,
                        wholesale: wholesale,
                        sending: _sending,
                        couponRejected: _couponRejected,
                        couponCtrl: _couponCtrl,
                        customerNameCtrl: _customerNameCtrl,
                        customerNameFocus: _customerNameFocus,
                        recentCustomers: _recentCustomers,
                        customerPhoneCtrl: _customerPhoneCtrl,
                        addressCtrl: _addressCtrl,
                        slotCtrl: _slotCtrl,
                        onApplyCoupon: (code) => _applyCoupon(cubit, code),
                        onSetCustomer: () => _setCustomer(cubit),
                        onSetDelivery: () => _setDelivery(cubit),
                        // SHOP-F1: identity ON routes the CTA to the checkout
                        // page (the submit handoff lives THERE  same
                        // cart.submitQuote call); flag OFF = today's direct
                        // _send, byte-identical.
                        onSend: shopIdentity
                            ? () => context.push('/home/checkout')
                            : () => _send(cubit, wholesale),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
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
    // T2b: controller/focus are page-owned, seeded ONCE per code  rebuilds
    // and list recycling reuse them, so the field keeps its text.
    final noteCtrl = _noteControllers.putIfAbsent(
      code,
      () => TextEditingController(text: l.note ?? ''),
    );
    final noteFocus = _noteFocus.putIfAbsent(code, FocusNode.new);
    final note = l.note;
    // SHOP-W4B3: identity branch first  flag OFF falls through to today's
    // GlassCard row untouched (byte-identical rendering). The controller/
    // focus seeding above runs in BOTH branches (page-owned state contract).
    if (shopIdentity) {
      return _identityLine(
        context,
        cubit,
        l,
        strategy,
        noteCtrl,
        noteFocus,
        note,
      );
    }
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
                      '#${p.code} • ${formatMoney(price)} ${str.egp}',
                      style: tt.bodySmall,
                    ),
                    // B9-1: preemptive floor hint  the worker should not
                    // discover the min order at submit time (S-15 block).
                    // Same copy/style as the detail page; hidden when it
                    // doesn't constrain (minQty/qtyMultiple == 1 is noise).
                    if (p.minQty > 1 || p.qtyMultiple > 1)
                      Text(
                        '${str.minOrder('${p.minQty}', str.unitLabel(p.unit))}'
                        '${p.qtyMultiple > 1 ? ' • ${str.qtyMultipleOf('${p.qtyMultiple}')}' : ''}',
                        style: tt.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                // CATALOG-UX round 8: was str.remove  the minus button is
                // NOT delete; the wrong a11y label read "delete" to screen
                // readers and sighted users hovering it.
                tooltip: str.qtyDecrease,
                icon: const Icon(Icons.remove_circle_outline_rounded),
                onPressed: () => cubit.setQty(p.code, l.qty - 1),
              ),
              Text('${l.qty}', style: tt.titleMedium),
              // B9-5: the plus twin of the minus tooltip  screen readers
              // announce the action, not an unlabeled icon.
              IconButton(
                tooltip: str.qtyIncrease,
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () => cubit.setQty(p.code, l.qty + 1),
              ),
              IconButton(
                tooltip: str.remove,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _removeLineWithUndo(cubit, l),
              ),
            ],
          ),
          // T2b: per-line note  open editor, collapsed preview, or affordance.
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

  // SHOP-W4B3: website-identity quote line (SHOP_IDENTITY=true only)
  // Mirror of the handoff README §8 "Quote line" anatomy on the ShopSurface
  // tokens: 80×80 image (1 px line fence, surfaceRaised fallback) · name
  // (14/600) + "Code <code>" (mono 11, inkFaint) · remove `x` at the end ·
  // tier/option tags (mono 10, bordered) · stepper on the start side (40 px
  // hairline box, mono number), line total on the end side (mono 14/500 +
  // currency, with the unit price "30 / pack" in mono 10 below) · 20 px
  // vertical padding · 1 px bottom rule. Every money/qty figure routes
  // through W2's formatMoney (LATIN digits  the §3.1/§12.3 verdict).
  // Behavior is UNTOUCHED  pixels only: the same page-owned controller/
  // focus seeding runs above, the callbacks are the SAME closures (setQty,
  // _removeLineWithUndo, _toggleNote, setNote), the floor hint keeps the
  // exact flag-off expression, and the note section below is the flag-off
  // code verbatim (ambient styling  not part of the handoff anatomy).
  // The per-line tier/option tags are DESCRIPTIVE: the cart carries one
  // cart-wide tier and no per-line option selection yet (W4B2 precedent —
  // cart option wiring = later wave); the tags render the line's tier and
  // the product's W3-DATA option labels.
  // MISSING LABELS (frozen l10n): none  tags reuse str.wholesale/str.retail;
  // option labels are options_json data.
  Widget _identityLine(
    BuildContext context,
    CartCubit cubit,
    CartLine l,
    PriceStrategy strategy,
    TextEditingController noteCtrl,
    FocusNode noteFocus,
    String? note,
  ) {
    final str = context.str;
    final c = ShopSurface.of(context);
    final tt = Theme.of(context).textTheme;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final p = l.product;
    final code = p.code;
    // E4-PERLINE: the row is LINE-resolved  the tag, the unit price and the
    // total read the line's OWN tier (stamp wins; unstamped follows the
    // quote-level strategy), never the cart-wide strategy alone.
    final resolvedTier = l.tier ??
        (strategy is WholesaleStrategy
            ? QuoteTier.wholesale
            : QuoteTier.retail);
    final lineStrategy = resolvedTier == QuoteTier.wholesale
        ? WholesaleStrategy()
        : RetailStrategy();
    final price = lineStrategy.price(p);
    final options = _identityOptions(p.optionsJson, isAr);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                  imageUrl: p.imagePath,
                  fit: BoxFit.cover,
                  cacheWidth: 240,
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
                      str.productName(p.nameAr, p.nameEn),
                      style: _identityText(
                        context,
                        c,
                        14,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${str.pdfCode} ${p.code}',
                      style: _identityText(
                        context,
                        c,
                        11,
                        mono: true,
                        color: c.inkFaint,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        // E4-PERLINE (B2): the tag IS the tap affordance 
                        // it renders the LINE's resolved tier and cycles it
                        // via setTier on tap. The tag's look is untouched
                        // (existing tokens only, no new colors).
                        Semantics(
                          button: true,
                          label: resolvedTier == QuoteTier.wholesale
                              ? str.wholesale
                              : str.retail,
                          child: GestureDetector(
                            onTap: () => cubit.setTier(
                              code,
                              resolvedTier == QuoteTier.wholesale
                                  ? QuoteTier.retail
                                  : QuoteTier.wholesale,
                            ),
                            child: _identityTag(
                              context,
                              resolvedTier == QuoteTier.wholesale
                                  ? str.wholesale
                                  : str.retail,
                            ),
                          ),
                        ),
                        if (options != null)
                          for (final o in options)
                            _identityTag(context, o.label),
                      ],
                    ),
                    // B9-1: preemptive floor hint  the EXACT flag-off
                    // expression, exactly once (test-pinned copy).
                    if (p.minQty > 1 || p.qtyMultiple > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${str.minOrder('${p.minQty}', str.unitLabel(p.unit))}'
                          '${p.qtyMultiple > 1 ? ' • ${str.qtyMultipleOf('${p.qtyMultiple}')}' : ''}',
                          style: _identityText(
                            context,
                            c,
                            12,
                            color: c.inkMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                // Same a11y label as the flag-off trash (CATALOG-UX round 8).
                tooltip: str.remove,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => _removeLineWithUndo(cubit, l),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // §8 quantity stepper (small, 40 px): hairline box, mono
              // number, internal 1 px separators  the SAME callbacks and
              // tooltips as the flag-off row (minus never disabled; floors
              // block at submit  logic unchanged).
              Container(
                height: ShopSize.stepper,
                decoration: BoxDecoration(border: Border.all(color: c.line)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _identityStepBtn(
                      context,
                      Icons.remove_circle_outline_rounded,
                      str.qtyDecrease,
                      () => cubit.setQty(code, l.qty - 1),
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 40),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: BorderDirectional(
                          start: BorderSide(color: c.line),
                          end: BorderSide(color: c.line),
                        ),
                      ),
                      child: Text(
                        '${l.qty}',
                        style: _identityText(context, c, 14, mono: true),
                      ),
                    ),
                    _identityStepBtn(
                      context,
                      Icons.add_circle_outline_rounded,
                      str.qtyIncrease,
                      () => cubit.setQty(code, l.qty + 1),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 4,
                    children: [
                      Text(
                        formatMoney(l.total(strategy)),
                        style: _identityText(
                          context,
                          c,
                          14,
                          mono: true,
                          weight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        str.egp,
                        style: _identityText(
                          context,
                          c,
                          10,
                          mono: true,
                          color: c.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${formatMoney(price)} / ${str.unitLabel(p.unit)}',
                    style: _identityText(
                      context,
                      c,
                      10,
                      mono: true,
                      color: c.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // T2b: per-line note  open editor, collapsed preview, or
          // affordance (verbatim flag-off branches; same controllers).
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

  /// One identity stepper button (inside the hairline box): 38 px square
  /// (40 box − the 1 px border pair), zero padding, tooltip preserved.
  Widget _identityStepBtn(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback? onPressed,
  ) => SizedBox.square(
    dimension: ShopSize.stepper - 2,
    child: IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: onPressed,
      padding: EdgeInsets.zero,
    ),
  );
}

// SHOP-W4B3: identity helpers (SHOP_IDENTITY=true only)

/// SHOP-W4B3 identity text styles (mono = tabular LATIN digits; the body
/// family swaps with the language)  all reading the surface ink roles.
/// Verbatim twin of W4B2's product-page helper (private to that library —
/// part files cannot import it, so the quote page carries its own copy).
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
  fontSize: size,
  fontWeight: weight,
  height: height,
  fontFeatures: mono ? const [FontFeature.tabularFigures()] : null,
  color: color ?? c.ink,
);

/// W3-DATA options_json (canonical [{key, ar, en}] TEXT) → display pairs
/// for the identity tags. Verbatim twin of W4B2's parser: type-guards,
/// never hard casts  any malformed payload → null (tags skipped).
List<({String key, String label})>? _identityOptions(String? raw, bool isAr) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.isEmpty) return null;
    final out = <({String key, String label})>[];
    for (final entry in decoded) {
      if (entry is! Map) return null;
      final key = entry['key'];
      final label = isAr ? entry['ar'] : entry['en'];
      if (key is! String || key.isEmpty) return null;
      if (label is! String || label.isEmpty) return null;
      out.add((key: key, label: label));
    }
    return out;
  } catch (_) {
    return null;
  }
}

/// E4-PERLINE (B2): the resolved per-line tiers DISAGREE  the mixed-cart
/// signal (footer chip, receipt pill, history pill, CSV cell, PDF label).
/// A line resolves to ITS stamp; an unstamped (legacy) line follows the
/// quote-level strategy  an all-unstamped cart is never mixed (today's
/// behavior byte-identical).
bool quoteLinesMixed(CartState cart, PriceStrategy strategy) {
  if (cart.lines.isEmpty) return false;
  QuoteTier resolve(CartLine l) => l.tier ??
      (strategy is WholesaleStrategy
          ? QuoteTier.wholesale
          : QuoteTier.retail);
  final first = resolve(cart.lines.first);
  return cart.lines.any((l) => resolve(l) != first);
}

/// §8 tag (mono 10, 8×4 padding, 1 px line border)  the tier/option tags
/// on an identity quote line. Mirror of W4B1's card chip on paper.
Widget _identityTag(BuildContext context, String label) {
  final c = ShopSurface.of(context);
  final isAr = Directionality.of(context) == TextDirection.rtl;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: c.surface,
      border: Border.all(color: c.line),
    ),
    child: Text(
      isAr ? label : label.toUpperCase(),
      style: TextStyle(
        fontFamily: ShopFonts.mono,
        fontFamilyFallback: const [ShopFonts.bodyArabic],
        fontSize: 10,
        height: 1.5,
        letterSpacing: isAr ? 0 : 0.5,
        color: c.inkMuted,
      ),
    ),
  );
}
