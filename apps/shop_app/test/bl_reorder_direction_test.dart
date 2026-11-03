import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/reorder.dart';

/// BL-WAVE F7 pin (additive): reorder clamps (round-DOWN), never rounds up.
/// 229 seed: minQty 24, qtyMultiple 12 — 25 lands 24, not 36.
void main() {
  late AppDatabase db;
  late ProductRepository products;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    products = ProductRepository(db: db, company: CompanyConfig('supplies'));
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'BL-WAVE F7: 25 on a 24/12 row reorders as 24 (clamp, not round-up)',
    () async {
      final p229 = (await products.byCode('229'))!;
      expect(p229.minQty, 24);
      expect(p229.qtyMultiple, 12);
      final lines = reorderQuoteLines(
        items: [
          QuoteItem(
            id: 'i1',
            companyId: 'supplies',
            quoteId: 'q1',
            productId: p229.id,
            qty: 25,
            priceSnapshot: 40,
          ),
        ],
        shelf: {p229.id: p229},
      );
      expect(lines, hasLength(1));
      expect(lines.single.qty, 24);
      expect(lines.single.qty, isNot(36));
    },
  );

  test(
    'BL-WAVE F7: exact 24 passes through; below-floor 7 heals to 24',
    () async {
      final p229 = (await products.byCode('229'))!;
      final exact = reorderQuoteLines(
        items: [
          QuoteItem(
            id: 'i1',
            companyId: 'supplies',
            quoteId: 'q1',
            productId: p229.id,
            qty: 24,
            priceSnapshot: 40,
          ),
        ],
        shelf: {p229.id: p229},
      );
      expect(exact.single.qty, 24);
      final healed = reorderQuoteLines(
        items: [
          QuoteItem(
            id: 'i2',
            companyId: 'supplies',
            quoteId: 'q1',
            productId: p229.id,
            qty: 7,
            priceSnapshot: 40,
          ),
        ],
        shelf: {p229.id: p229},
      );
      expect(healed.single.qty, 24);
    },
  );
}
