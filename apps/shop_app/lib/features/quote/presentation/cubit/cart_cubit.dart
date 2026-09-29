import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// One cart line — the [Product] row is snapshotted at add-time, so the
/// submitted `price_snapshot` is the price the user saw. Tier switches
/// recompute from the snapshot's two prices (same result, no reload).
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

  @override
  List<Object?> get props => [lines];
}

/// In-memory cart (matches the demo). Persistence happens once, at submit,
/// inside [QuoteService]'s transaction — never line-by-line.
class CartCubit extends Cubit<CartState> {
  CartCubit() : super(const CartState());

  void add(Product p) {
    final lines = [...state.lines];
    final i = lines.indexWhere((l) => l.product.code == p.code);
    if (i < 0) {
      lines.add(CartLine(product: p, qty: 1));
    } else {
      lines[i] = CartLine(product: p, qty: lines[i].qty + 1);
    }
    emit(CartState(lines: lines));
  }

  void remove(String code) {
    emit(CartState(lines: state.lines.where((l) => l.product.code != code).toList()));
  }

  /// Zero or negative removes the line.
  void setQty(String code, int qty) {
    if (qty <= 0) {
      remove(code);
      return;
    }
    emit(CartState(
        lines: state.lines
            .map((l) => l.product.code == code ? CartLine(product: l.product, qty: qty) : l)
            .toList()));
  }

  void clear() => emit(const CartState());
}
