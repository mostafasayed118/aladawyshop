import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/data/most_ordered.dart';

/// FIX-WAVE E-6: the ranking sort was UNSTABLE — products with equal total
/// qty scrambled between rebuilds. Ties now break by the product's
/// first-seen order in the items, so the shelf order is deterministic.
void main() {
  test('equal totals keep a deterministic (first-seen) order', () {
    final shelf = {
      'id-a': _product('id-a', 'A'),
      'id-b': _product('id-b', 'B'),
    };
    final now = DateTime(2026, 1, 2, 12);
    final quotes = [
      Quote(
        id: 'q1',
        companyId: 'supplies',
        status: 'sent',
        totalRetail: 0,
        totalWholesale: 0,
        createdAt: now
            .subtract(const Duration(hours: 1))
            .millisecondsSinceEpoch,
      ),
    ];
    // Equal totals (2 == 2); B's row is the FIRST item encountered.
    List<MostOrderedEntry> aggregate() => mostOrderedProducts(
      quotes: quotes,
      items: [
        QuoteItem(
          id: 'i1',
          companyId: 'supplies',
          quoteId: 'q1',
          productId: 'id-b',
          qty: 2,
          priceSnapshot: 10,
        ),
        QuoteItem(
          id: 'i2',
          companyId: 'supplies',
          quoteId: 'q1',
          productId: 'id-a',
          qty: 2,
          priceSnapshot: 10,
        ),
      ],
      shelf: shelf,
      now: now,
    );

    final run1 = aggregate();
    final run2 = aggregate();
    expect(run1.map((e) => e.product.id).toList(), ['id-b', 'id-a']);
    expect(
      run2.map((e) => e.product.id).toList(),
      run1.map((e) => e.product.id).toList(),
    );
  });
}

Product _product(String id, String code) => Product(
  id: id,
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
