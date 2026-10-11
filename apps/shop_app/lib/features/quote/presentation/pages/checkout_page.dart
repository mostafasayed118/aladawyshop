import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/rating/data/rating_prefs.dart';
import 'package:shop_app/features/rating/presentation/rating_prompt_card.dart';
import 'package:shop_app/features/rating/review_prompter.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/shared/utils/bidi_isolate.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/data/egypt_governorates.dart';
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

part 'checkout_sections.dart';

/// SHOP-F1 CHECKOUT  the identity-native order page (handoff README §8
/// row 12). Reachability is the FLAG GATE and lives at the CALLER (the
/// quote-page CTA + route launch fire only when SHOP_IDENTITY is ON) —
/// inside the page there is nothing to flag-gate: no flag-off design
/// exists for checkout, so the page reads no flag.
///
/// Anatomy: single column  name (2–80), Egyptian mobile (W2), governorate
/// (27 Egypt pairs), address, optional email + business, notes (≤ 2000),
/// then the summary (lines count + TOTAL via formatMoney  LATIN digits,
/// read-only cart state), the payment radio pair, and a full-width 44 px
/// [Place order] (disabled until valid). Labels 14/500 above fields, 20 px
/// rows, `*` in red.
///
/// THE HANDOFF IS THE EXISTING SUBMIT  verbatim: the same
/// `cart.submitQuote(...)` call the quote page makes, with its `_send`
/// choreography mirrored (stable id, outbox snapshot, clear, haptics, sync
/// trigger, queued/sent snackbar + receipt action, typed Quote*Exception
/// handling). Governorate + address compose the ONE delivery-address
/// payload home through the SAME `setDelivery` mirror the footer uses;
/// §8 fields with no payload home (email, business, notes, payment) stay
/// page-local  a payload extension is a separate contract task
/// (three-mirror rule), never smuggled in here.
///
/// SHOP-TRIM-2 precedent: the §8 anatomy pieces live in the
/// `checkout_sections.dart` part of THIS library (500L cap, AGENTS §4.8) —
/// same privates, no public surface.
class CheckoutPage extends StatefulWidget {
  /// B4b-3 seam (house ScanPage/QuotePage precedent): production resolves
  /// via GetIt; tests inject fakes.
  final OutboxService? outboxService;

  /// TIPS-2 seam (same house precedent): the native-review prompter  the
  /// real impl is plugin-backed and lives ONLY behind this seam; tests
  /// never construct it.
  final ReviewPrompter? reviewPrompter;

  const CheckoutPage({super.key, this.outboxService, this.reviewPrompter});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _mobileCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _businessCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  /// Every entry controller  dispose/clear loops iterate this one list.
  List<TextEditingController> get _ctrls => [
    _nameCtrl,
    _mobileCtrl,
    _addressCtrl,
    _emailCtrl,
    _businessCtrl,
    _notesCtrl,
  ];

  /// Q-FIX-4: ONE merged listenable over all six controllers  the scoped
  /// validity signal. Only the CTA + the email error row subscribe
  /// (ListenableBuilder), so a keystroke no longer setState-rebuilds the
  /// whole BlocBuilder body. Not disposed: a passive composite holding
  /// controller refs only (the controllers own disposal).
  late final Listenable _fieldsListenable = Listenable.merge(_ctrls);

  /// Governorate index into [kEgyptGovernorates]  null = not picked yet.
  int? _govIndex;

  /// Quote-request is the default (ordering IS a quote).
  _CheckoutPayment _payment = _CheckoutPayment.quote;

  /// S-15 G7 twin: stable client quote id across user-visible retries until
  /// success; a fresh id mints only after a successful submit.
  String? _pendingQuoteId;

  bool _sending = false;
  String? _error;

  /// B4b-3 seam: a constructor-passed instance ALWAYS wins (test fakes),
  /// otherwise resolve via GetIt (production).
  OutboxService get _outbox => widget.outboxService ?? sl<OutboxService>();

  /// TIPS-2 seam: same shape as [_outbox]  constructor fake wins in tests,
  /// GetIt resolves the real impl in production.
  ReviewPrompter get _reviewPrompter =>
      widget.reviewPrompter ?? sl<ReviewPrompter>();

  @override
  void initState() {
    super.initState();
    // B11-1 twin: the customer identity hydrates from the cart state
    // (restore may have resurrected a persisted draft). The ADDRESS stays
    // unseeded deliberately: checkout composes `<governorate>، <address>`
    // into the payload's one delivery-address home  seeding it would
    // double-compose a previous visit's value.
    final cart = context.read<CartCubit>().state;
    _nameCtrl.text = cart.customerName ?? '';
    _mobileCtrl.text = cart.customerPhone ?? '';
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  // ── §8 validation (inline errorText; the CTA is disabled until valid) ──

  /// A typed-but-invalid value shows its inline error at once; an EMPTY
  /// required field stays quiet (the disabled CTA is the signal).
  String? get _nameError {
    final n = _nameCtrl.text.trim();
    if (n.isEmpty) return null;
    return (n.length < 2 || n.length > 80)
        ? context.str.checkoutNameLength
        : null;
  }

  String? get _mobileError {
    final raw = _mobileCtrl.text.trim();
    if (raw.isEmpty) return null;
    return _egyptMobileRe.hasMatch(_stripMobileSeparators(raw))
        ? null
        : context.str.checkoutInvalidMobile;
  }

  /// Optional email: empty passes, a typed value must match the house
  /// mailbox shape (else the CTA stays disabled + inline error shows).
  String? get _emailError {
    final v = _emailCtrl.text.trim();
    if (v.isEmpty) return null;
    return _emailShapeRe.hasMatch(v) ? null : context.str.invalidEmail;
  }

  bool get _formValid {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    return name.length >= 2 &&
        name.length <= 80 &&
        _egyptMobileRe.hasMatch(
          _stripMobileSeparators(_mobileCtrl.text.trim()),
        ) &&
        (email.isEmpty || _emailShapeRe.hasMatch(email)) &&
        _govIndex != null &&
        _addressCtrl.text.trim().isNotEmpty;
  }

  /// Governorate + address compose the delivery-address payload home via
  /// the SAME setDelivery mirror the quote footer uses  slot note + fee
  /// ride through unchanged (setDelivery replaces the whole draft).
  /// Q-FIX-1: the directionality is a CONTEXT read  the submit path
  /// captures it before its first await and passes it in, so a pop
  /// mid-submit never touches a dead tree here.
  void _mirrorDelivery(CartCubit cart, bool isAr) {
    final i = _govIndex;
    final gov = i == null ? null : kEgyptGovernorates[i];
    final addr = _addressCtrl.text.trim();
    final composed = addr.isEmpty
        ? null
        : gov == null
        ? addr
        : '${isAr ? gov.ar : gov.en}${isAr ? '، ' : ', '}$addr';
    cart.setDelivery(
      address: composed,
      slotNote: cart.state.deliverySlotNote,
      fee: cart.state.deliveryFee,
    );
  }

  /// Q-FIX-2: the SAME keystroke mirror the quote footer's customer fields
  /// use (quote_footer.dart onSetCustomer → quote_page _setCustomer shape):
  /// both texts, empty → null, RAW (untrimmed) exactly like the footer  so
  /// checkout-typed identity survives a pop like quote-page identity (the
  /// debounced quote-draft save owns persistence; the submit still reads the
  /// controllers directly, so the payload is unchanged).
  void _mirrorCustomer(CartCubit cart) {
    final name = _nameCtrl.text;
    final phone = _mobileCtrl.text;
    cart.setCustomer(
      name: name.isEmpty ? null : name,
      phone: phone.isEmpty ? null : phone,
    );
  }

  /// Q-FIX-3: the address field's UI budget equals the payload budget  the
  /// submit composes `<governorate><separator><address>` into ONE 280-char
  /// home, so the typed budget shrinks by the SELECTED governorate's prefix
  /// (floored at 1 so the field stays usable in any directionality).
  /// CHOICE (of the brief's two options): per-governorate maxLength  the
  /// LengthLimitingTextInputFormatter stops the overrun at the keyboard,
  /// which no inline error can (the text is already past the cap by then).
  int get _addressMaxLength {
    final i = _govIndex;
    if (i == null) return maxDeliveryFieldLength;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final gov = kEgyptGovernorates[i];
    final prefixLength =
        '${isAr ? gov.ar : gov.en}${isAr ? '، ' : ', '}'.length;
    final capped = maxDeliveryFieldLength - prefixLength;
    return capped > 0 ? capped : 1;
  }

  /// Mounted-safe inline error set (post-await context reads guard here).
  void _fail(String Function() msg) {
    if (!mounted) return;
    setState(() => _error = msg());
  }

  /// THE EXISTING SUBMIT HANDOFF  verbatim mirror of quote_page `_send`
  /// (same call, same payload keys, same choreography, same typed errors).
  /// Q-FIX-1: mounted guards at every await boundary (pop mid-submit must
  /// not touch the dead tree) + the directionality captured before the
  /// first await (the one context read this flow owns).
  Future<void> _placeOrder(CartCubit cart, bool wholesale) async {
    final isAr = Directionality.of(context) == TextDirection.rtl;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // TASK 33-S2 twin: snapshot the outbox BEFORE the local write —
      // queued/sent stay honest (no "sent" promise while queued/offline).
      final drainedBefore = (await _outbox.pendingCount()) == 0;
      if (!mounted) return;
      _pendingQuoteId ??= const Uuid().v4();
      _mirrorDelivery(cart, isAr);
      // SHOP-F2: captured BEFORE the submit  _clearFields() wipes the
      // controllers below, and the thank-you page's counter-call sentence
      // carries the same values the payload does.
      final customerName = _blankNull(_nameCtrl.text);
      final customerPhone = _blankNull(_mobileCtrl.text);
      final quoteId = await cart.submitQuote(
        wholesale: wholesale,
        quoteId: _pendingQuoteId,
        customerName: customerName,
        customerPhone: customerPhone,
      );
      if (!mounted) return;
      _pendingQuoteId = null;
      cart.clear();
      _clearFields();
      // R3: success beat  fires ONLY on the success path above.
      AdawyHaptics.success();
      if (!mounted) return;
      // Trigger 4 (§3): debounced push 2s after the local write.
      final sync = context.read<SyncCubit>();
      sync.syncAfterWrite();
      if (!mounted) return;
      final queued = !sync.state.online || !drainedBefore;
      if (queued) {
        // QUEUED HONESTY (TASK 33-S2): an offline/undrained submit keeps
        // today's queued-snackbar landing  the thank-you page promises a
        // same-working-day call, which a queued submit cannot.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.str.quoteSentQueued),
            action: SnackBarAction(
              label: context.str.shopQuoteReceiptTitle,
              onPressed: () => context.push('/home/quotes/$quoteId'),
            ),
          ),
        );
      } else {
        // SHOP-F2: the identity thank-you landing (§9 'Thank you' row).
        // No flag read here  THIS page is only reachable behind the flag
        // (F1 caller gate), so flag-OFF submits never run this code.
        context.push(
          Uri(
            path: '/home/thank-you',
            queryParameters: {
              'id': quoteId,
              'name': ?customerName,
              'phone': ?customerPhone,
            },
          ).toString(),
        );
        // TIPS-2: the quote-submit SUCCESS state is entered (the thank-you
        // landing  the only auto-entered success state; the queued branch
        // above deliberately keeps the snackbar, TASK 33-S2 honesty). The
        // dialog is shown AFTER the push so it lands over the thank-you
        // page, never under it. Fire-and-forget: the submit handoff is
        // already done  the coordinator persists the incremented count
        // FIRST, then decides, then shows.
        const prefs = RatingPrefs();
        // R-FIX-2 call-site note: the coordinator starts only AFTER the
        // route stack settles (one endOfFrame). The dialog push must not
        // share the turn with go_router's own push  a DialogRoute pushed
        // mid page-diff is silently dropped and the ask never shows
        // (proven in checkout_rating_glue_test.dart: the same dialog shown
        // one frame later survives). No UX change: the ask still lands
        // over the thank-you page, one frame later.
        unawaited(
          WidgetsBinding.instance.endOfFrame.then((_) {
            if (!mounted) return;
            maybePromptRating(
              context,
              prompter: _reviewPrompter,
              readSuccessCount: prefs.readSuccessCount,
              writeSuccessCount: prefs.writeSuccessCount,
              readGateState: prefs.readGateState,
              writeLastAskedAt: prefs.writeLastAskedAt,
              writeNeverAsk: prefs.writeNeverAsk,
              // R-FIX-2: the ATOMIC bump  concurrent thank-you landings can
              // no longer lose an increment (one serialized read-modify-write
              // inside [RatingPrefs.bumpSuccessCount]).
              bumpSuccessCount: prefs.bumpSuccessCount,
            );
          }),
        );
      }
    } on QuoteVanishedException catch (e) {
      // S-15 G5 twin: auto-strip vanished codes, NO submit.
      for (final code in e.codes) {
        cart.remove(code);
      }
      _fail(() => context.str.quoteStrippedVanished(e.codes.join(', ')));
    } on QuoteSoftDeletedException catch (e) {
      // S-15 G4 twin: soft-deleted lines block the whole submit.
      _fail(() => context.str.quoteBlockedDeleted(e.codes.join(', ')));
    } on QuoteFloorException catch (e) {
      // S-15 twin: floors block  each line names code + floor.
      _fail(
        () => e.violations
            .map((v) => context.str.quoteFloor(v.code, v.minQty, v.qtyMultiple))
            .join('\n'),
      );
    } on QuoteDeliveryException catch (e) {
      // SHOP-CLOSE-LOOP twin: the 280 caps are mirrored client-side.
      _fail(
        () => e.fields
            .map(
              (f) => context.str.deliveryTooLong(
                f == QuoteDeliveryField.address
                    ? context.str.deliveryAddress
                    : context.str.deliverySlot,
              ),
            )
            .join('\n'),
      );
    } catch (e, s) {
      _fail(() => appErrorMessage(e, stack: s));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// B11-1 twin: the entry controllers reset WITH the cubit's clear() —
  /// stale texts must not linger. Q-FIX-1: early-return when unmounted
  /// BEFORE any tree/notification work (mirror of quote_page
  /// `_clearEntryFields` discipline  clearing a disposed controller would
  /// notify a dead ChangeNotifier).
  void _clearFields() {
    if (!mounted) return;
    for (final c in _ctrls) {
      c.clear();
    }
    setState(() {
      _govIndex = null;
      _payment = _CheckoutPayment.quote;
    });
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
      appBar: AdawyAppBar(title: str.quoteTitle),
      body: BlocBuilder<CartCubit, CartState>(
        builder: (context, cart) {
          final cubit = context.read<CartCubit>();
          if (cart.lines.isEmpty) {
            // Submit-clear twin: after a placed order the cart is empty —
            // the same localized empty copy as the quote page.
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(str.quoteEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          final strategy = wholesale ? WholesaleStrategy() : RetailStrategy();
          return AdawyContentWidth(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        _error!,
                        style: tt.bodySmall?.copyWith(color: scheme.error),
                      ),
                    ),
                  // Q-FIX-2: name/phone mirror the identity into the cart on
                  // every keystroke (the quote footer's onSetCustomer twin) —
                  // the emit is these two fields' ONLY rebuild driver, same
                  // as the quote page. Q-FIX-4: no setState here.
                  _CheckoutFieldRow(
                    ctrl: _nameCtrl,
                    label: str.checkoutName,
                    error: _nameError,
                    maxLength: 80,
                    onChanged: (_) => _mirrorCustomer(cubit),
                  ),
                  _CheckoutFieldRow(
                    ctrl: _mobileCtrl,
                    label: str.checkoutMobile,
                    error: _mobileError,
                    maxLength: 16,
                    keyboardType: TextInputType.phone,
                    hint: ltrRun(str.phoneHint),
                    onChanged: (_) => _mirrorCustomer(cubit),
                  ),
                  _CheckoutGovRow(
                    govIndex: _govIndex,
                    onChanged: (i) => setState(() => _govIndex = i),
                  ),
                  // Q-FIX-3 + Q-FIX-4: the address budget shrinks by the
                  // selected governorate's composed prefix (payload budget =
                  // UI budget); no onChanged  the CTA's ListenableBuilder
                  // owns this field's validity signal.
                  _CheckoutFieldRow(
                    ctrl: _addressCtrl,
                    label: str.deliveryAddress,
                    maxLength: _addressMaxLength,
                    maxLines: 2,
                  ),
                  // Q-FIX-4: the email row is the one field whose inline
                  // error lives OUTSIDE the bloc emit chain  a scoped
                  // ListenableBuilder rebuilds ONLY this row per keystroke.
                  ListenableBuilder(
                    listenable: _fieldsListenable,
                    builder: (context, _) => _CheckoutFieldRow(
                      ctrl: _emailCtrl,
                      label: str.checkoutEmailOptional,
                      error: _emailError,
                      isRequired: false,
                      keyboardType: TextInputType.emailAddress,
                    ),
                  ),
                  _CheckoutFieldRow(
                    ctrl: _businessCtrl,
                    label: str.checkoutBusinessOptional,
                    isRequired: false,
                  ),
                  _CheckoutFieldRow(
                    ctrl: _notesCtrl,
                    label: str.checkoutNotes,
                    isRequired: false,
                    maxLength: 2000,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 20),
                  _CheckoutSummary(str: str, cart: cart, strategy: strategy),
                  const SizedBox(height: 20),
                  _CheckoutPaymentSection(
                    payment: _payment,
                    onPick: (v) => setState(() => _payment = v),
                  ),
                  const SizedBox(height: 20),
                  // §8: full-width 44 px Place order  disabled until valid;
                  // the same spinner logic as the footer CTA. Q-FIX-4: the
                  // CTA validity rides the controllers' merged listenable
                  // (scoped rebuild), NOT a full-page setState; the enabled/
                  // disabled semantics are identical (gov/payment/sending
                  // changes still reach it through the page rebuild).
                  ListenableBuilder(
                    listenable: _fieldsListenable,
                    builder: (context, _) => SizedBox(
                      width: double.infinity,
                      height: ShopSize.touchTarget,
                      child: FilledButton(
                        onPressed: (_sending || !_formValid)
                            ? null
                            : () => _placeOrder(cubit, wholesale),
                        child: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(str.checkoutPlaceOrder),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
