import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';

/// BL-WAVE T1 additive pins (owner-ratified 2026-10-15): addQty is
/// snap-down-scoped — an off-multiple entry TOTAL snaps down to the
/// nearest multiple only when the snap still holds minQty; under-min,
/// mult-1, and on-multiple-below-min entry stays legacy-raw. Pure cubit
/// tests (no drafts store, no DB): the default CartCubit() runs
/// in-memory, so no timers and no I/O.
void main() {
  Product row(String code, {required int minQty, required int qtyMultiple}) =>
      Product(
        id: 'id-$code',
        companyId: 'supplies',
        code: code,
        nameAr: 'تست',
        nameEn: 'test',
        category: 'cat',
        retailPrice: 10,
        unit: 'pack',
        imagePath: 'assets/products/$code.webp',
        bestSeller: false,
        minQty: minQty,
        qtyMultiple: qtyMultiple,
        isNew: false,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );

  group('BL-WAVE T1 addQty snap-down (min 10 / mult 5 semantics)', () {
    test('insert 12 snaps DOWN to 10 (off-multiple, snap holds min)',
        () {
      final cart = CartCubit();
      addTearDown(cart.close);
      final p = row('T12', minQty: 10, qtyMultiple: 5);
      cart.addQty(p, 12);
      expect(cart.state.lines.single.qty, 10);
    });

    test('insert 17 snaps DOWN to 15 (shipped 12-vs-10 class killed)', () {
      final cart = CartCubit();
      addTearDown(cart.close);
      final p = row('T17', minQty: 10, qtyMultiple: 5);
      cart.addQty(p, 17);
      expect(cart.state.lines.single.qty, 15);
    });

    test('insert 7 stays RAW 7 (snap would under-hold the floor)', () {
      final cart = CartCubit();
      addTearDown(cart.close);
      final p = row('T7', minQty: 10, qtyMultiple: 5);
      cart.addQty(p, 7);
      expect(cart.state.lines.single.qty, 7);
    });

    test('insert 5 stays RAW 5 (on-multiple below min = legacy staging)',
        () {
      final cart = CartCubit();
      addTearDown(cart.close);
      final p = row('T5', minQty: 10, qtyMultiple: 5);
      cart.addQty(p, 5);
      expect(cart.state.lines.single.qty, 5);
    });

    test('mult-1 rows pass everything through RAW (2 and 7, under and '
        'above min)', () {
      final cart = CartCubit();
      addTearDown(cart.close);
      final p = row('T1X', minQty: 3, qtyMultiple: 1);
      cart.addQty(p, 2);
      expect(cart.state.lines.single.qty, 2, reason: 'mult-1 stays legacy');
      cart.remove(p.code);
      cart.addQty(p, 7);
      expect(cart.state.lines.single.qty, 7);
    });

    test('existing-line accumulation: 10 held + 2 entry = 12 total -> 10',
        () {
      final cart = CartCubit();
      addTearDown(cart.close);
      final p = row('TACC', minQty: 10, qtyMultiple: 5);
      cart.addQty(p, 10); // on-multiple floor landing (raw)
      cart.addQty(p, 2); // entry total 12 -> snap-down-scoped
      expect(cart.state.lines.single.qty, 10);
    });
  });
}
