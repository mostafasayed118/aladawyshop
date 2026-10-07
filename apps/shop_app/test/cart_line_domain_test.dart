import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/services/cart_line.dart';

/// SHOP-DIP (S1): pins that the CartLine construction rules — the 280-note
/// cap enforced at CONSTRUCTION (release-safe ArgumentError, not an assert)
/// — survive the move from the presentation cubit to the domain layer.
void main() {
  Product p({String code = 'T1'}) => Product(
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
    minQty: 1,
    qtyMultiple: 1,
    isNew: false,
    updatedAt: DateTime.now().millisecondsSinceEpoch,
  );

  test('CartLine at the domain path: note cap enforced at construction', () {
    // 280 = the cap itself — accepted.
    final atCap = CartLine(
      product: p(),
      qty: 1,
      note: 'a' * CartLine.maxNoteLength,
    );
    expect(atCap.note!.length, CartLine.maxNoteLength);

    // 281 = one over — rejected BEFORE any submit path.
    expect(
      () => CartLine(
        product: p(),
        qty: 1,
        note: 'a' * (CartLine.maxNoteLength + 1),
      ),
      throwsArgumentError,
    );

    // null note = none — always valid.
    expect(CartLine(product: p(), qty: 1).note, isNull);
  });
}
