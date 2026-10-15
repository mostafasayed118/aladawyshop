import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/services/cart_line.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';
import 'package:shop_app/features/quote/services/quantity_rules.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

import 'cart_state.dart';

/// SHOP-DIP (S1): the cart-line VALUE TYPE lives in
/// `features/quote/services/cart_line.dart` (moved out of domain/ by
/// P5  it is data-flavored: it imports the Drift Product row);
/// the cubit keeps all cart state/logic. Re-exported so the 13
/// existing call sites (quote_page + 12 test files) keep resolving
/// it from this import.
export 'package:shop_app/features/quote/services/cart_line.dart';

export 'cart_state.dart';

/// In-memory cart with device-local draft persistence (S-15 G1).
///
/// [drafts] null = in-memory only (direct-construction tests / UI harnesses).
/// With a store, every mutation schedules ONE debounced full-cart save
/// (rapid stepper taps collapse into a single write); [restore] rebuilds
/// state at boot from the persisted codes; [clear] deletes the draft
/// immediately. Draft survives logout (PM P5)  nothing here is user-scoped.
class CartCubit extends Cubit<CartState> {
  final CartDraftStore? drafts;
  final ProductRepository? products;

  /// TASK 34-P5 seam: submit goes through the cubit  the quote page never
  /// touches `sl<QuoteService>` directly. Null = direct-construction tests /
  /// UI harnesses that never submit.
  final QuoteService? quotes;

  /// SHOP-CLOSE-LOOP seam: fetches the SERVER coupon catalog (production:
  /// `DioCouponCatalog.fetch` tear-off  PostgREST + member JWT,
  /// silent-empty on any failure). Null = tests / harnesses without a
  /// backend: every apply degrades to the typed invalid failure.
  final Future<List<CouponDefinition>> Function()? couponCatalog;
  final Duration saveDebounce;
  Timer? _saveTimer;

  /// While true (boot restore), mutations skip scheduling a save  the
  /// restore's own re-persist (pruned set) owns the table during that window.
  bool _hydrating = false;

  CartCubit({
    this.drafts,
    this.products,
    this.quotes,
    this.couponCatalog,
    this.saveDebounce = const Duration(milliseconds: 300),
  }) : super(const CartState());

  /// TASK 34-P5 seam: submits the CURRENT cart through [QuoteService]
  /// (fresh-price guards + floors + stable quote id all live there). Throws
  /// [StateError] when the service was never wired (harness cubits).
  /// SHOP-CLOSE-LOOP: the applied coupon CODE + the delivery draft texts
  /// ride along (always-emit quote-level payload keys, null when absent).
  Future<String> submitQuote({
    required bool wholesale,
    String? quoteId,
    String? customerName,
    String? customerPhone,
  }) {
    final service = quotes;
    if (service == null) {
      throw StateError('CartCubit.submitQuote: QuoteService not wired');
    }
    return service.submitQuote(
      lines: state.lines,
      wholesale: wholesale,
      couponCode: state.coupon?.code,
      deliveryAddress: state.deliveryAddress,
      deliverySlot: state.deliverySlotNote,
      // B10-1: page-owned fields win when provided (same shape as the
      // delivery draft  the state carries what the page typed).
      customerName: customerName ?? state.customerName,
      customerPhone: customerPhone ?? state.customerPhone,
      quoteId: quoteId,
    );
  }

  /// E4-PERLINE: [tier] stamps the NEW line CONCRETELY (B3  the global
  /// tier is copied at add time, never re-read later); null = unstamped
  /// (legacy callers), pricing falls back to the strategy. A qty-bump MERGE
  /// keeps the line's existing stamp + note.
  void add(Product p, {QuoteTier? tier}) {
    final lines = [...state.lines];
    final i = lines.indexWhere((l) => l.product.code == p.code);
    if (i < 0) {
      lines.add(CartLine(product: p, qty: 1, tier: tier));
    } else {
      lines[i] = CartLine(
        product: p,
        qty: lines[i].qty + 1,
        note: lines[i].note,
        tier: lines[i].tier,
      );
    }
    emit(CartState(lines: lines));
    _scheduleDraftSave();
  }

  /// BL-WAVE T1 (owner-ratified 2026-10-15): snap-down-scoped quantity
  /// entry — ONLY an off-multiple entry total snaps down to the nearest
  /// multiple, and only when the snap still holds the row's minQty.
  /// Under-min, mult-1, and on-multiple-below-min staging stays
  /// legacy-raw; [add] remains legacy +1 per QA-2 ruling leg #5.
  void addQty(Product p, int qty, {QuoteTier? tier}) {
    final lines = [...state.lines];
    final i = lines.indexWhere((l) => l.product.code == p.code);
    // BL-WAVE T1: the predicate runs on the ENTRY TOTAL (held + new),
    // never per-entry, and never through clampQty (that would heal
    // under-min UP — a frozen legacy staging shape).
    final total = (i < 0 ? 0 : lines[i].qty) + qty;
    var landed = total;
    final mult = p.qtyMultiple;
    if (mult > 1 && total % mult != 0) {
      final floored = (total ~/ mult) * mult;
      if (floored >= p.minQty) landed = floored;
    }
    if (i < 0) {
      lines.add(CartLine(product: p, qty: landed, tier: tier));
    } else {
      lines[i] = CartLine(
        product: p,
        qty: landed,
        note: lines[i].note,
        tier: lines[i].tier,
      );
    }
    emit(CartState(lines: lines));
    _scheduleDraftSave();
  }

  void remove(String code) {
    emit(
      CartState(
        lines: state.lines.where((l) => l.product.code != code).toList(),
      ),
    );
    _scheduleDraftSave();
  }

  /// Zero or negative removes the line. QA-2 UNFREEZE (2026-10-15,
  /// owner-ratified): any other qty clamps to the row's VALID envelope
  /// via [clampQty] BEFORE the emit — the state can never hold a quantity
  /// the submit floor guard would reject.
  void setQty(String code, int qty) {
    if (qty <= 0) {
      remove(code);
      return;
    }
    emit(
      CartState(
        lines: state.lines
            .map(
              (l) => l.product.code == code
                  ? CartLine(
                      product: l.product,
                      qty: clampQty(
                        qty,
                        minQty: l.product.minQty,
                        qtyMultiple: l.product.qtyMultiple,
                      ),
                      note: l.note,
                      tier: l.tier,
                    )
                  : l,
            )
            .toList(),
      ),
    );
    _scheduleDraftSave();
  }

  /// T2a: sets/clears one line's note (the field UI itself is T2b). The cap
  /// is enforced by the [CartLine] constructor; an unknown code is a no-op.
  void setNote(String code, String? note) {
    emit(
      CartState(
        lines: state.lines
            .map(
              (l) => l.product.code == code
                  ? CartLine(
                      product: l.product,
                      qty: l.qty,
                      note: note,
                      tier: l.tier,
                    )
                  : l,
            )
            .toList(),
      ),
    );
    _scheduleDraftSave();
  }

  /// E4-PERLINE (B2): flips one line's tier  the row's tier tag is the tap
  /// affordance. Note-style: rebuilds just that line (the stamp is the
  /// line's own now), unknown code is a no-op.
  void setTier(String code, QuoteTier tier) {
    emit(
      CartState(
        lines: state.lines
            .map(
              (l) => l.product.code == code
                  ? CartLine(
                      product: l.product,
                      qty: l.qty,
                      note: l.note,
                      tier: tier,
                    )
                  : l,
            )
            .toList(),
      ),
    );
    _scheduleDraftSave();
  }

  /// SHOP-CLOSE-LOOP: validates + applies a coupon AGAINST THE SERVER
  /// CATALOG  one fetch per apply (silent-empty on any failure, so offline
  /// ⇒ no coupons apply and the field degrades to the typed invalid line).
  /// Throws [CouponFailure.invalid] for a code the catalog doesn't know and
  /// [CouponFailure.expired] past the validity window; both map onto the
  /// single dedicated `str.couponInvalid` line (all coupon rejections share
  /// one user-facing copy). No draft save: the coupon does not persist (no
  /// schema change).
  /// Q-FIX-16: ONE in-flight gate  repeated taps can never fire concurrent
  /// catalog fetches (the second call no-ops), and the cubit never emits
  /// after a close that raced the fetch. [applyingCoupon] is the footer's
  /// `enabled` wiring.
  bool _applyingCoupon = false;

  /// Public in-flight read  [AdawyCouponField]'s `enabled` in the footer.
  bool get applyingCoupon => _applyingCoupon;

  Future<void> applyCoupon(String code, {DateTime? now}) async {
    if (_applyingCoupon) return;
    _applyingCoupon = true;
    try {
      final fetch = couponCatalog;
      final catalog = fetch == null
          ? const <CouponDefinition>[]
          : await fetch();
      if (isClosed) return;
      final def = CouponEngine.find(code, catalog: catalog);
      if (def == null) throw CouponFailure.invalid(code.trim());
      CouponEngine.ensureValid(def, now: now);
      emit(state.copyWith(coupon: def));
      // B11-1: the applied coupon now persists (its CODE  the definition is
      // re-resolved from the server catalog at restore).
      _scheduleDraftSave();
    } finally {
      _applyingCoupon = false;
    }
  }

  /// SHOP-CLIENT: removes the applied coupon (display reverts to [CartState.total]).
  void clearCoupon() {
    emit(state.copyWith(coupon: null));
    // B11-1: removal persists too  a restored draft must not resurrect a
    // coupon the user explicitly cleared.
    _scheduleDraftSave();
  }

  /// SHOP-CLIENT: sets/clears the in-memory delivery draft  null clears a
  /// field. Never persisted (no DB columns). SHOP-CLOSE-LOOP: the address +
  /// slot note DO ride the submit payload now (strings <=280 chars, capped
  /// by [QuoteService]'s mirrored guard); `fee` stays client-only display —
  /// the server owns the delivery fee and never accepts one from the
  /// payload; the PDF preview footer is the display surface.
  void setDelivery({String? address, String? slotNote, double? fee}) {
    emit(
      state.copyWith(
        deliveryAddress: address,
        deliverySlotNote: slotNote,
        deliveryFee: fee,
      ),
    );
    // B11-1: the delivery texts now persist (previously in-memory only —
    // the doc comment above's "no DB columns" is superseded by quote_draft).
    _scheduleDraftSave();
  }

  /// B11-1: mirrors the customer identity into the state (the page calls
  /// this on every keystroke, same pattern as `_setDelivery`); null clears
  /// a field. Persists via the same debounced quote-draft save.
  void setCustomer({String? name, String? phone}) {
    emit(state.copyWith(customerName: name, customerPhone: phone));
    _scheduleDraftSave();
  }

  /// Submit-success clear (quote_page `_send` calls this ONLY after
  /// `submitQuote` returns  every failure handler skips it). Deletes the
  /// persisted draft NOW, not debounced: a crash after submit must never
  /// resurrect a submitted cart. A debounced save already in flight cannot
  /// win the race  Drift serializes statements on the single connection, so
  /// the clear's delete always lands AFTER that transaction commits.
  void clear() {
    _saveTimer?.cancel();
    _saveTimer = null;
    emit(const CartState());
    unawaited(drafts?.clear());
  }

  /// Boot restore (S-15 G1): read the persisted (code, qty) pairs and resolve
  /// each code against the CURRENT shelf  fresh [Product] rows, never a
  /// persisted price snapshot (PM P2; the server recomputes money anyway).
  /// Unknown codes are pruned silently; the pruned set is re-persisted so the
  /// table converges before the next save.
  /// SHOP-CLIENT: restore preserves the in-memory coupon + delivery draft
  /// (copyWith, not a fresh state)  they survive a restore; the coupon
  /// still dies with the process (no draft column, SERVER-NEEDED).
  ///
  /// CATALOG-UX round 3: returns the restored line count (0 = nothing to
  /// restore / all pruned) so the boot caller can show the one-line
  /// "draft restored" snackbar without re-reading the state.
  /// B11-1: also restores the quote-LEVEL draft (delivery texts + customer
  /// identity + coupon)  coupon restore RE-RESOLVES the persisted code
  /// against the server catalog via [applyCoupon]; any failure (offline,
  /// expired, deleted) is swallowed and the coupon simply doesn't restore
  /// (the server owns coupon truth). The draft row keeps the code so a
  /// later successful apply path isn't needed  the user just retypes.
  Future<int> restore() async {
    final drafts = this.drafts;
    final products = this.products;
    if (drafts == null || products == null || isClosed) return 0;
    _hydrating = true;
    try {
      final rows = await drafts.load();
      if (isClosed) return 0;
      // Q-FIX-18: ONE set-query for the whole draft (was: one `byCode` per
      // row)  same code → product map shape as QuoteService.submitQuote;
      // unknown codes are still pruned silently, in the same row order.
      final shelf = <String, Product>{
        for (final p in await products.byCodes([
          for (final r in rows) r.code,
        ]))
          p.code: p,
      };
      final lines = <CartLine>[];
      final kept = <({String code, int qty, String? note, String? tier})>[];
      // QA-2 UNFREEZE (2026-10-15, owner-ratified): tracks whether any
      // restored qty healed so the persisted draft converges this boot.
      var healedQty = false;
      for (final r in rows) {
        if (r.qty <= 0) continue; // never written by us; defensive
        final p = shelf[r.code];
        if (p == null) continue; // unknown code  pruned silently (PM P2)
        // QA-2 UNFREEZE (2026-10-15, owner-ratified): a persisted qty
        // predating a floor change (or a legacy bad value) heals to the
        // row's valid envelope — the persisted-invalid bug closed at boot.
        final qty = clampQty(
          r.qty,
          minQty: p.minQty,
          qtyMultiple: p.qtyMultiple,
        );
        healedQty = healedQty || qty != r.qty;
        kept.add((code: r.code, qty: qty, note: r.note, tier: r.tier));
        // E4-PERLINE: the draft tier string parses back (unknown/NULL ->
        // null  the line falls back to the strategy, legacy behavior).
        lines.add(
          CartLine(
            product: p,
            qty: qty,
            note: r.note,
            tier: QuoteTier.tryParse(r.tier),
          ),
        );
      }
      final quote = await drafts.loadQuote();
      if (isClosed) return 0;
      emit(
        state.copyWith(
          lines: lines,
          deliveryAddress: quote?.deliveryAddress,
          deliverySlotNote: quote?.deliverySlotNote,
          customerName: quote?.customerName,
          customerPhone: quote?.customerPhone,
        ),
      );
      if (kept.length != rows.length || healedQty) {
        await drafts.replaceAll(kept);
      }
      final couponCode = quote?.couponCode;
      if (couponCode != null) {
        try {
          await applyCoupon(couponCode);
        } on CouponFailure {
          // expired/unknown at restore time  drop silently, keep the rest.
        }
      }
      return lines.length;
    } finally {
      _hydrating = false;
    }
  }

  void _scheduleDraftSave() {
    final drafts = this.drafts;
    if (drafts == null || _hydrating || isClosed) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDebounce, () {
      if (isClosed) return;
      // Q-FIX-19: drafts are best-effort — a Drift failure must not become
      // an unhandled zone error (both saves swallow it).
      unawaited(
        drafts
            .replaceAll([
              for (final l in state.lines)
                (
                  code: l.product.code,
                  qty: l.qty,
                  note: l.note,
                  tier: l.tier?.wireName,
                ),
            ])
            .catchError((_) {}),
      );
      // B11-1: the quote-level snapshot rides the SAME debounce window —
      // one timer, both tables converge together (clear() deletes both).
      unawaited(
        drafts
            .saveQuote((
              couponCode: state.coupon?.code,
              deliveryAddress: state.deliveryAddress,
              deliverySlotNote: state.deliverySlotNote,
              customerName: state.customerName,
              customerPhone: state.customerPhone,
            ))
            .catchError((_) {}),
      );
    });
  }

  @override
  Future<void> close() {
    _saveTimer?.cancel();
    _saveTimer = null;
    return super.close();
  }
}
