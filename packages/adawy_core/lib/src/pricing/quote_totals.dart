import 'package:dartz/dartz.dart';

/// Discount-aware quote pricing (CORE-SERVER batch)  pure functions over
/// plain numbers, no IO, no clocks of its own (`now` is always injected).
/// The sync/money contract mirrors the server side: `quotes` keeps GROSS
/// tier totals (`total_retail`/`total_wholesale`, never zeroed  canonical
/// invariant) plus a separate `discount_amount`; the NET is
/// `gross + deliveryFee - discount`, clamped at zero so a coupon can never
/// price a quote negative.
///
/// Coupon codes use the server's sanitized token charset
/// `[A-Za-z0-9_-]{1,64}` (push_outbox_batch v14)  the same shape is
/// validated client-side so obviously-bad input never reaches the network.

/// Why a coupon was rejected. All three map to the single user-facing
/// `str.couponInvalid` line; the distinction exists for tests and logging.
enum CouponRejection {
  /// Empty, wrong charset, or over 64 chars  fails the server token rule.
  malformed,

  /// Not present in the (company-scoped) coupon registry.
  unknown,

  /// Present but past its expiry instant.
  expired,
}

/// A coupon offer as stored in the registry: the absolute amount off (in
/// the quote currency, > 0) and an optional expiry instant (null = never
/// expires).
class CouponOffer {
  final double amountOff;
  final DateTime? expiresAt;

  const CouponOffer({required this.amountOff, this.expiresAt});
}

/// A VALIDATED coupon: the sanitized code plus the amount actually offered.
/// Only [resolveCoupon] constructs one  callers cannot skip validation.
class Coupon {
  final String code;
  final double amountOff;

  const Coupon({required this.code, required this.amountOff});
}

/// The coupon registry as pure data: code -> offer. The app maps a
/// company-scoped DB/DTO read onto this; tests use literals.
typedef CouponBook = Map<String, CouponOffer>;

final RegExp _couponCodeShape = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// Validates [rawCode] against [book] at instant [now].
///
/// Order of verdicts: format first (the server token rule
/// `^[A-Za-z0-9_-]{1,64}$`, applied after trimming surrounding whitespace),
/// then existence, then expiry  `now` at-or-after the expiry instant is
/// already expired. A registered offer with a non-positive amount is
/// malformed data and is rejected as [CouponRejection.malformed] (never
/// silently applied). `Right(coupon)` is safe to hand to [computeTotals].
Either<CouponRejection, Coupon> resolveCoupon(
  String rawCode, {
  required CouponBook book,
  required DateTime now,
}) {
  final code = rawCode.trim();
  if (!_couponCodeShape.hasMatch(code)) {
    return left(CouponRejection.malformed);
  }
  final offer = book[code];
  if (offer == null) return left(CouponRejection.unknown);
  if (offer.amountOff <= 0) return left(CouponRejection.malformed);
  final expiry = offer.expiresAt;
  if (expiry != null && !now.isBefore(expiry)) {
    return left(CouponRejection.expired);
  }
  return right(Coupon(code: code, amountOff: offer.amountOff));
}

/// Discount-aware totals for one quote.
class QuoteTotals {
  /// Gross goods value (the tier-resolved sum of line prices).
  final double subtotal;

  /// Delivery fee on top of [subtotal] (0 when the quote ships free).
  final double deliveryFee;

  /// The applied discount  the offered amount CAPPED at
  /// `subtotal + deliveryFee`, so the net never goes negative.
  final double discount;

  /// `subtotal + deliveryFee - discount` (>= 0 by construction).
  final double total;

  const QuoteTotals({
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.total,
  });
}

/// Computes discount-aware totals. [coupon] is optional  pass the
/// `Right` value of [resolveCoupon], or null for an undiscounted quote.
/// The discount is capped at the gross (`subtotal + deliveryFee`): an
/// over-large coupon zeroes the total, it never inverts it.
QuoteTotals computeTotals({
  required double subtotal,
  double deliveryFee = 0,
  Coupon? coupon,
}) {
  final gross = subtotal + deliveryFee;
  final offered = coupon?.amountOff ?? 0;
  final discount = offered.clamp(0.0, gross).toDouble();
  return QuoteTotals(
    subtotal: subtotal,
    deliveryFee: deliveryFee,
    discount: discount,
    total: gross - discount,
  );
}
