import 'package:adawy_core/adawy_core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';

/// CORE-SERVER batch: coupon validation + discount-aware totals — pure
/// gates mirroring the server contract (token charset [A-Za-z0-9_-]{1,64},
/// expiry inclusive-at-instant, discount capped at the gross).
void main() {
  final now = DateTime.utc(2026, 10, 15, 12);
  final book = <String, CouponOffer>{
    'WELCOME10': const CouponOffer(amountOff: 10),
    'SUMMER25': CouponOffer(
      amountOff: 25,
      expiresAt: DateTime.utc(2026, 10, 1),
    ),
    'FIFTY': const CouponOffer(amountOff: 50),
  };

  group('resolveCoupon', () {
    test('valid never-expiring coupon -> Right', () {
      final r = resolveCoupon('WELCOME10', book: book, now: now);
      expect(r.isRight(), isTrue);
      final c = (r as Right<CouponRejection, Coupon>).value;
      expect(c.code, 'WELCOME10');
      expect(c.amountOff, 10);
    });

    test('valid coupon before its expiry instant -> Right', () {
      final r = resolveCoupon(
        'SUMMER25',
        book: book,
        now: DateTime.utc(2026, 9, 30),
      );
      expect(r.isRight(), isTrue);
    });

    test('coupon at its expiry instant -> expired (boundary inclusive)', () {
      final r = resolveCoupon(
        'SUMMER25',
        book: book,
        now: DateTime.utc(2026, 10, 1),
      );
      expect(leftValue(r), CouponRejection.expired);
    });

    test('coupon after its expiry instant -> expired', () {
      final r = resolveCoupon('SUMMER25', book: book, now: now);
      expect(leftValue(r), CouponRejection.expired);
    });

    test('unregistered code -> unknown', () {
      final r = resolveCoupon('NOPE', book: book, now: now);
      expect(leftValue(r), CouponRejection.unknown);
    });

    test('empty code -> malformed', () {
      expect(
        leftValue(resolveCoupon('', book: book, now: now)),
        CouponRejection.malformed,
      );
    });

    test('65-char code -> malformed (cap is 64)', () {
      final long = 'A' * 65;
      expect(
        leftValue(resolveCoupon(long, book: book, now: now)),
        CouponRejection.malformed,
      );
    });

    test('64-char code passes the length cap', () {
      final ok = <String, CouponOffer>{
        'A' * 64: const CouponOffer(amountOff: 1),
      };
      expect(resolveCoupon('A' * 64, book: ok, now: now).isRight(), isTrue);
    });

    test('charset outside [A-Za-z0-9_-] -> malformed (injection posture)', () {
      expect(
        leftValue(resolveCoupon('DROP;--', book: book, now: now)),
        CouponRejection.malformed,
      );
      expect(
        leftValue(resolveCoupon('كود', book: book, now: now)),
        CouponRejection.malformed,
      );
      expect(
        leftValue(resolveCoupon('AB CD', book: book, now: now)),
        CouponRejection.malformed,
      );
    });

    test('surrounding whitespace is trimmed before the charset check', () {
      final r = resolveCoupon('  WELCOME10  ', book: book, now: now);
      expect(r.isRight(), isTrue);
    });

    test('registered offer with non-positive amount -> malformed data', () {
      final bad = <String, CouponOffer>{
        'FREE': const CouponOffer(amountOff: 0),
      };
      expect(
        leftValue(resolveCoupon('FREE', book: bad, now: now)),
        CouponRejection.malformed,
      );
    });
  });

  group('computeTotals', () {
    test('no coupon — total = subtotal + fee, discount 0', () {
      final t = computeTotals(subtotal: 100, deliveryFee: 15);
      expect(t.discount, 0);
      expect(t.total, 115);
      expect(t.subtotal, 100);
      expect(t.deliveryFee, 15);
    });

    test('deliveryFee defaults to 0', () {
      final t = computeTotals(subtotal: 100);
      expect(t.total, 100);
    });

    test('coupon smaller than the gross is applied in full', () {
      final t = computeTotals(
        subtotal: 100,
        deliveryFee: 15,
        coupon: const Coupon(code: 'WELCOME10', amountOff: 10),
      );
      expect(t.discount, 10);
      expect(t.total, 105);
    });

    test(
      'coupon larger than the gross caps at the gross — total 0, never negative',
      () {
        final t = computeTotals(
          subtotal: 30,
          coupon: const Coupon(code: 'FIFTY', amountOff: 50),
        );
        expect(t.discount, 30);
        expect(t.total, 0);
      },
    );

    test('cap covers the fee too — discount never inverts the net', () {
      final t = computeTotals(
        subtotal: 30,
        deliveryFee: 20,
        coupon: const Coupon(code: 'FIFTY', amountOff: 50),
      );
      expect(t.discount, 50);
      expect(t.total, 0);
    });

    test('zero subtotal with fee — coupon eats the fee first', () {
      final t = computeTotals(
        subtotal: 0,
        deliveryFee: 20,
        coupon: const Coupon(code: 'FIFTY', amountOff: 50),
      );
      expect(t.discount, 20);
      expect(t.total, 0);
    });

    test('resolved-coupon round trip: Either value feeds computeTotals', () {
      final r = resolveCoupon('WELCOME10', book: book, now: now);
      final coupon = (r as Right<CouponRejection, Coupon>).value;
      final t = computeTotals(subtotal: 80, coupon: coupon);
      expect(t.total, 70);
    });
  });
}

T leftValue<T>(Either<dynamic, dynamic> e) =>
    (e as Left<dynamic, dynamic>).value as T;
