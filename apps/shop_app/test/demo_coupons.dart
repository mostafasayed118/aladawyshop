import 'package:shop_app/features/quote/services/coupon_engine.dart';

/// The old client-only demo catalog, demoted to a TEST FIXTURE
/// (SHOP-CLOSE-LOOP). Production applies coupons against the SERVER catalog
/// (`DioCouponCatalog` — PostgREST `coupons`, member JWT); tests fake the
/// seam with this list. Server rows are amount-only (fixed) — the percent
/// entries here exist to keep exercising the engine's percent path.
final List<CouponDefinition> demoCouponCatalog = [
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
  // Not const-constructible (DateTime is not const) — expired fixture for
  // the typed-expired tests.
  CouponDefinition(
    code: 'EXPIRED1',
    kind: CouponKind.fixed,
    value: 10,
    validUntil: DateTime(2026, 9, 30, 23, 59, 59),
  ),
];
