import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// One cart line — the [Product] row is snapshotted at add-time, so the
/// submitted `price_snapshot` is the price the user saw. Tier switches
/// recompute from the snapshot's two prices (same result, no reload).
/// S-15: the snapshot is display-only now — restore re-resolves FRESH rows
/// and submit re-resolves fresh money (CART-SUBMIT), so a line held open
/// across a pull may briefly show a stale price (accepted, display-only).
class CartLine extends Equatable {
  /// Per-line free-text note cap (T2a). The server answers 422 FINAL for a
  /// longer note (push_outbox_batch `invalid_lines`), so the client enforces
  /// the cap BEFORE submit — the UI field (T2b) reads this for `maxLength`.
  static const maxNoteLength = 280;

  final Product product;
  final int qty;

  /// Optional per-line note — null = none (the payload key is ALWAYS emitted,
  /// null when empty: MNT-09 key-set stays stable). The cap is enforced HERE
  /// (not an assert — release-safe too): the server answers 422 FINAL for a
  /// longer note, so an oversized one must never leave the client.
  final String? note;
  CartLine({required this.product, required this.qty, this.note}) {
    final n = note;
    if (n != null && n.length > maxNoteLength) {
      throw ArgumentError(
        'note exceeds CartLine.maxNoteLength ($maxNoteLength): '
        '${n.length} chars',
      );
    }
  }

  double total(PriceStrategy s) => s.price(product) * qty;

  @override
  List<Object?> get props => [product, qty, note];
}

/// SHOP-CLOSE-LOOP: `coupon` is the applied coupon definition — its CODE
/// rides the submit payload (registry-validated server-side; the discount is
/// computed SERVER-side as `least(coupon.amount, chosen-tier gross)`), while
/// the client-side [CartState.discount] figure stays display-only. The
/// delivery draft fields (`deliveryAddress`/`deliverySlotNote`/
/// `deliveryFee`) are IN-MEMORY: address + slot note ride the payload as
/// strings; the fee stays client-only display (no fee schedule exists — the
/// server owns delivery fee and never accepts one from the payload). They
/// survive [CartCubit.restore] (copyWith preservation) but not process
/// death — the draft store schema carries no delivery columns.
class CartState extends Equatable {
  final List<CartLine> lines;
  final CouponDefinition? coupon;
  final String? deliveryAddress;
  final String? deliverySlotNote;
  final double? deliveryFee;

  /// copyWith sentinel — lets explicit nulls CLEAR an optional field while
  /// omitted ones keep the current value.
  static const Object _unset = Object();
  const CartState({
    this.lines = const [],
    this.coupon,
    this.deliveryAddress,
    this.deliverySlotNote,
    this.deliveryFee,
  });

  int get count => lines.fold(0, (n, l) => n + l.qty);
  double total(PriceStrategy s) => lines.fold(0, (n, l) => n + l.total(s));

  /// Coupon discount against the CURRENT lines + tier — recomputed live so
  /// qty edits re-clamp; a stale/expired coupon degrades to 0 (the display
  /// never breaks; apply-time validation lives on the cubit).
  double discount(PriceStrategy s, {DateTime? now}) {
    final c = coupon;
    if (c == null) return 0;
    try {
      return CouponEngine.compute(def: c, subtotal: total(s), now: now);
    } on CouponFailure {
      return 0;
    }
  }

  /// Display total: subtotal − coupon discount + delivery fee (fee counts
  /// only when positive), clamped at zero. Equals [total] with no extras,
  /// so existing screens render byte-identical text today.
  double payable(PriceStrategy s, {DateTime? now}) {
    final fee = deliveryFee;
    final value =
        total(s) -
        discount(s, now: now) +
        (fee != null && fee > 0 ? fee : 0);
    return value < 0 ? 0 : value;
  }

  CartState copyWith({
    List<CartLine>? lines,
    Object? coupon = _unset,
    Object? deliveryAddress = _unset,
    Object? deliverySlotNote = _unset,
    Object? deliveryFee = _unset,
  }) => CartState(
    lines: lines ?? this.lines,
    coupon: coupon == _unset ? this.coupon : coupon as CouponDefinition?,
    deliveryAddress: deliveryAddress == _unset
        ? this.deliveryAddress
        : deliveryAddress as String?,
    deliverySlotNote: deliverySlotNote == _unset
        ? this.deliverySlotNote
        : deliverySlotNote as String?,
    deliveryFee: deliveryFee == _unset
        ? this.deliveryFee
        : deliveryFee as double?,
  );

  @override
  List<Object?> get props => [
    lines,
    coupon,
    deliveryAddress,
    deliverySlotNote,
    deliveryFee,
  ];
}

/// In-memory cart with device-local draft persistence (S-15 G1).
///
/// [drafts] null = in-memory only (direct-construction tests / UI harnesses).
/// With a store, every mutation schedules ONE debounced full-cart save
/// (rapid stepper taps collapse into a single write); [restore] rebuilds
/// state at boot from the persisted codes; [clear] deletes the draft
/// immediately. Draft survives logout (PM P5) — nothing here is user-scoped.
class CartCubit extends Cubit<CartState> {
  final CartDraftStore? drafts;
  final ProductRepository? products;

  /// TASK 34-P5 seam: submit goes through the cubit — the quote page never
  /// touches `sl<QuoteService>` directly. Null = direct-construction tests /
  /// UI harnesses that never submit.
  final QuoteService? quotes;

  /// SHOP-CLOSE-LOOP seam: fetches the SERVER coupon catalog (production:
  /// `DioCouponCatalog.fetch` tear-off — PostgREST + member JWT,
  /// silent-empty on any failure). Null = tests / harnesses without a
  /// backend: every apply degrades to the typed invalid failure.
  final Future<List<CouponDefinition>> Function()? couponCatalog;
  final Duration saveDebounce;
  Timer? _saveTimer;

  /// While true (boot restore), mutations skip scheduling a save — the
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
  Future<String> submitQuote({required bool wholesale, String? quoteId}) {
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
      quoteId: quoteId,
    );
  }

  void add(Product p) {
    final lines = [...state.lines];
    final i = lines.indexWhere((l) => l.product.code == p.code);
    if (i < 0) {
      lines.add(CartLine(product: p, qty: 1));
    } else {
      // T2a: a qty bump keeps the line's note (same line, more units).
      lines[i] = CartLine(
        product: p,
        qty: lines[i].qty + 1,
        note: lines[i].note,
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

  /// Zero or negative removes the line.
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
                  // T2a: qty edits keep the line's note.
                  ? CartLine(product: l.product, qty: qty, note: l.note)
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
                  ? CartLine(product: l.product, qty: l.qty, note: note)
                  : l,
            )
            .toList(),
      ),
    );
    _scheduleDraftSave();
  }

  /// SHOP-CLOSE-LOOP: validates + applies a coupon AGAINST THE SERVER
  /// CATALOG — one fetch per apply (silent-empty on any failure, so offline
  /// ⇒ no coupons apply and the field degrades to the typed invalid line).
  /// Throws [CouponFailure.invalid] for a code the catalog doesn't know and
  /// [CouponFailure.expired] past the validity window; both map onto the
  /// single dedicated `str.couponInvalid` line (all coupon rejections share
  /// one user-facing copy). No draft save: the coupon does not persist (no
  /// schema change).
  Future<void> applyCoupon(String code, {DateTime? now}) async {
    final fetch = couponCatalog;
    final catalog = fetch == null
        ? const <CouponDefinition>[]
        : await fetch();
    final def = CouponEngine.find(code, catalog: catalog);
    if (def == null) throw CouponFailure.invalid(code.trim());
    CouponEngine.ensureValid(def, now: now);
    emit(state.copyWith(coupon: def));
  }

  /// SHOP-CLIENT: removes the applied coupon (display reverts to [CartState.total]).
  void clearCoupon() => emit(state.copyWith(coupon: null));

  /// SHOP-CLIENT: sets/clears the in-memory delivery draft — null clears a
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
  }

  /// Submit-success clear (quote_page `_send` calls this ONLY after
  /// `submitQuote` returns — every failure handler skips it). Deletes the
  /// persisted draft NOW, not debounced: a crash after submit must never
  /// resurrect a submitted cart. A debounced save already in flight cannot
  /// win the race — Drift serializes statements on the single connection, so
  /// the clear's delete always lands AFTER that transaction commits.
  void clear() {
    _saveTimer?.cancel();
    _saveTimer = null;
    emit(const CartState());
    unawaited(drafts?.clear());
  }

  /// Boot restore (S-15 G1): read the persisted (code, qty) pairs and resolve
  /// each code against the CURRENT shelf — fresh [Product] rows, never a
  /// persisted price snapshot (PM P2; the server recomputes money anyway).
  /// Unknown codes are pruned silently; the pruned set is re-persisted so the
  /// table converges before the next save.
  /// SHOP-CLIENT: restore preserves the in-memory coupon + delivery draft
  /// (copyWith, not a fresh state) — they survive a restore; the coupon
  /// still dies with the process (no draft column, SERVER-NEEDED).
  Future<void> restore() async {
    final drafts = this.drafts;
    final products = this.products;
    if (drafts == null || products == null || isClosed) return;
    _hydrating = true;
    try {
      final rows = await drafts.load();
      if (isClosed) return;
      final lines = <CartLine>[];
      final kept = <({String code, int qty, String? note})>[];
      for (final r in rows) {
        if (r.qty <= 0) continue; // never written by us; defensive
        final p = await products.byCode(r.code);
        if (p == null) continue; // unknown code — pruned silently (PM P2)
        kept.add(r);
        // T2b: the draft row carries the note back into the line.
        lines.add(CartLine(product: p, qty: r.qty, note: r.note));
      }
      emit(state.copyWith(lines: lines));
      if (kept.length != rows.length) {
        await drafts.replaceAll(kept);
      }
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
      unawaited(
        drafts.replaceAll([
          // T2b: the note rides with (code, qty) — full-cart save, same shape.
          for (final l in state.lines)
            (code: l.product.code, qty: l.qty, note: l.note),
        ]),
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
