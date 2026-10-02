/// Pure-Dart coupon engine (SHOP-CLIENT task 1) — percent + fixed discounts
/// with a subtotal cap and an optional per-coupon cap, typed failures.
///
/// NO Flutter / Drift / l10n imports: the engine carries no display strings —
/// callers map [CouponFailureKind] onto the dedicated `str.*` copy
/// (str.couponInvalid — one shared line for all rejections).
/// `now` is always caller-supplied so expiry is deterministic and testable.
///
/// SERVER-NEEDED (REPORT): [CouponEngine.demoCatalog] is client-only and
/// in-memory — real coupons need a server table + validation RPC, and the
/// quote payload keys to carry the discount (today the coupon is
/// display-only: it never touches the submit money path).
enum CouponKind { percent, fixed }

enum CouponFailureKind { invalid, expired }

/// Typed coupon failure — the offending [code] + a [kind] the UI maps to
/// existing `str.*` copy. No display strings live here.
class CouponFailure implements Exception {
  final CouponFailureKind kind;
  final String code;
  const CouponFailure.invalid(this.code) : kind = CouponFailureKind.invalid;
  const CouponFailure.expired(this.code) : kind = CouponFailureKind.expired;
  @override
  String toString() => 'CouponFailure.${kind.name}: $code';
}

/// One coupon definition. [value] is a percent (0–100, kind [CouponKind.percent])
/// or a flat EGP amount (kind [CouponKind.fixed]).
class CouponDefinition {
  final String code;
  final CouponKind kind;
  final double value;

  /// Optional per-coupon cap — the discount never exceeds it; the subtotal
  /// clamp still applies on top.
  final double? maxDiscount;

  /// Inclusive validity end; null = never expires. Compared against the
  /// caller-supplied `now` (the engine never reads the clock itself).
  final DateTime? validUntil;
  const CouponDefinition({
    required this.code,
    required this.kind,
    required this.value,
    this.maxDiscount,
    this.validUntil,
  });
}

class CouponEngine {
  /// CLIENT-ONLY demo catalog (SERVER-NEEDED in the task report). Codes are
  /// matched case-insensitively after trim. `final`, not `const` — DateTime
  /// is not const-constructible (dart:core).
  static final List<CouponDefinition> demoCatalog = [
    const CouponDefinition(
      code: 'WELCOME10',
      kind: CouponKind.percent,
      value: 10,
    ),
    const CouponDefinition(code: 'SAVE25', kind: CouponKind.fixed, value: 25),
    const CouponDefinition(
      code: 'BIG50',
      kind: CouponKind.percent,
      value: 20,
      maxDiscount: 50,
    ),
    CouponDefinition(
      code: 'EXPIRED1',
      kind: CouponKind.fixed,
      value: 10,
      validUntil: DateTime(2026, 9, 30, 23, 59, 59),
    ),
  ];

  /// Case-insensitive trimmed lookup; null = unknown code.
  static CouponDefinition? find(String code, {List<CouponDefinition>? catalog}) {
    final wanted = code.trim().toUpperCase();
    for (final def in catalog ?? demoCatalog) {
      if (def.code.toUpperCase() == wanted) return def;
    }
    return null;
  }

  /// Throws [CouponFailure.expired] past the inclusive validity window.
  static void ensureValid(CouponDefinition def, {DateTime? now}) {
    final until = def.validUntil;
    if (until == null) return;
    final at = now ?? DateTime.now();
    if (at.isAfter(until)) throw CouponFailure.expired(def.code);
  }

  /// Discount for [def] against [subtotal] — an expired coupon throws
  /// [CouponFailure.expired]; otherwise the amount is clamped to the
  /// coupon's own cap (when set) and to the subtotal, and is never negative.
  static double compute({
    required CouponDefinition def,
    required double subtotal,
    DateTime? now,
  }) {
    ensureValid(def, now: now);
    if (subtotal <= 0) return 0;
    var amount =
        def.kind == CouponKind.percent ? subtotal * def.value / 100 : def.value;
    final cap = def.maxDiscount;
    if (cap != null && amount > cap) amount = cap;
    if (amount > subtotal) amount = subtotal;
    if (amount < 0) amount = 0;
    return amount;
  }
}
