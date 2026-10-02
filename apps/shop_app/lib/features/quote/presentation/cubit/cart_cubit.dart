import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// One cart line — the [Product] row is snapshotted at add-time, so the
/// submitted `price_snapshot` is the price the user saw. Tier switches
/// recompute from the snapshot's two prices (same result, no reload).
/// S-15: the snapshot is display-only now — restore re-resolves FRESH rows
/// and submit re-resolves fresh money (CART-SUBMIT), so a line held open
/// across a pull may briefly show a stale price (accepted, display-only).
class CartLine extends Equatable {
  final Product product;
  final int qty;
  const CartLine({required this.product, required this.qty});

  double total(PriceStrategy s) => s.price(product) * qty;

  @override
  List<Object?> get props => [product, qty];
}

class CartState extends Equatable {
  final List<CartLine> lines;
  const CartState({this.lines = const []});

  int get count => lines.fold(0, (n, l) => n + l.qty);
  double total(PriceStrategy s) => lines.fold(0, (n, l) => n + l.total(s));

  CartState copyWith({List<CartLine>? lines}) =>
      CartState(lines: lines ?? this.lines);

  @override
  List<Object?> get props => [lines];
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
  final Duration saveDebounce;
  Timer? _saveTimer;

  /// While true (boot restore), mutations skip scheduling a save — the
  /// restore's own re-persist (pruned set) owns the table during that window.
  bool _hydrating = false;

  CartCubit({
    this.drafts,
    this.products,
    this.quotes,
    this.saveDebounce = const Duration(milliseconds: 300),
  }) : super(const CartState());

  /// TASK 34-P5 seam: submits the CURRENT cart through [QuoteService]
  /// (fresh-price guards + floors + stable quote id all live there). Throws
  /// [StateError] when the service was never wired (harness cubits).
  Future<String> submitQuote({required bool wholesale, String? quoteId}) {
    final service = quotes;
    if (service == null) {
      throw StateError('CartCubit.submitQuote: QuoteService not wired');
    }
    return service.submitQuote(
      lines: state.lines,
      wholesale: wholesale,
      quoteId: quoteId,
    );
  }

  void add(Product p) {
    final lines = [...state.lines];
    final i = lines.indexWhere((l) => l.product.code == p.code);
    if (i < 0) {
      lines.add(CartLine(product: p, qty: 1));
    } else {
      lines[i] = CartLine(product: p, qty: lines[i].qty + 1);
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
                  ? CartLine(product: l.product, qty: qty)
                  : l,
            )
            .toList(),
      ),
    );
    _scheduleDraftSave();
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
  Future<void> restore() async {
    final drafts = this.drafts;
    final products = this.products;
    if (drafts == null || products == null || isClosed) return;
    _hydrating = true;
    try {
      final rows = await drafts.load();
      if (isClosed) return;
      final lines = <CartLine>[];
      final kept = <({String code, int qty})>[];
      for (final r in rows) {
        if (r.qty <= 0) continue; // never written by us; defensive
        final p = await products.byCode(r.code);
        if (p == null) continue; // unknown code — pruned silently (PM P2)
        kept.add(r);
        lines.add(CartLine(product: p, qty: r.qty));
      }
      emit(CartState(lines: lines));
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
          for (final l in state.lines) (code: l.product.code, qty: l.qty),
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
