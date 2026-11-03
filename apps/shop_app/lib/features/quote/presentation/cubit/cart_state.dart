import 'package:adawy_core/adawy_core.dart' show Coupon, computeTotals;
import 'package:equatable/equatable.dart';

import 'package:shop_app/features/quote/services/cart_line.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// SHOP-CLOSE-LOOP: `coupon` is the applied coupon definition  its CODE
/// rides the submit payload (registry-validated server-side; the discount is
/// computed SERVER-side as `least(coupon.amount, chosen-tier gross)`), while
/// the client-side [CartState.discount] figure stays display-only. The
/// delivery draft fields (`deliveryAddress`/`deliverySlotNote`/
/// `deliveryFee`) are IN-MEMORY: address + slot note ride the payload as
/// strings; the fee stays client-only display (no fee schedule exists  the
/// server owns delivery fee and never accepts one from the payload). They
/// survive [CartCubit.restore] (copyWith preservation) but not process
/// death  the draft store schema carries no delivery columns.
class CartState extends Equatable {
  final List<CartLine> lines;
  final CouponDefinition? coupon;
  final String? deliveryAddress;
  final String? deliverySlotNote;
  final double? deliveryFee;

  /// B10-1: optional customer identity  same in-memory treatment as the
  /// delivery draft (rides the submit payload; survives restore via
  /// copyWith preservation; not persisted across process death).
  final String? customerName;
  final String? customerPhone;

  /// copyWith sentinel  lets explicit nulls CLEAR an optional field while
  /// omitted ones keep the current value.
  static const Object _unset = Object();
  const CartState({
    this.lines = const [],
    this.coupon,
    this.deliveryAddress,
    this.deliverySlotNote,
    this.deliveryFee,
    this.customerName,
    this.customerPhone,
  });

  int get count => lines.fold(0, (n, l) => n + l.qty);
  double total(PriceStrategy s) => lines.fold(0, (n, l) => n + l.total(s));

  /// Coupon discount against the CURRENT lines + tier  recomputed live so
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
  /// only when positive), clamped at zero. Delegates the net math to
  /// adawy_core's [computeTotals] (the server-mirror contract) so the clamp
  /// lives in ONE place. Equals [total] with no extras, so existing screens
  /// render byte-identical text today.
  double payable(PriceStrategy s, {DateTime? now}) {
    final fee = deliveryFee;
    final applied = coupon;
    final offer = applied == null
        ? null
        : Coupon(
            code: applied.code,
            amountOff: discount(s, now: now),
          );
    return computeTotals(
      subtotal: total(s),
      deliveryFee: fee != null && fee > 0 ? fee : 0,
      coupon: offer,
    ).total;
  }

  CartState copyWith({
    List<CartLine>? lines,
    Object? coupon = _unset,
    Object? deliveryAddress = _unset,
    Object? deliverySlotNote = _unset,
    Object? deliveryFee = _unset,
    Object? customerName = _unset,
    Object? customerPhone = _unset,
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
    customerName: customerName == _unset
        ? this.customerName
        : customerName as String?,
    customerPhone: customerPhone == _unset
        ? this.customerPhone
        : customerPhone as String?,
  );

  @override
  List<Object?> get props => [
    lines,
    coupon,
    deliveryAddress,
    deliverySlotNote,
    deliveryFee,
    customerName,
    customerPhone,
  ];
}
