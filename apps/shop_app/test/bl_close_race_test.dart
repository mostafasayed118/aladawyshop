import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';

/// BL-WAVE F8 pin (additive): close racing `loadQuote` returns 0,
/// never emits after close.
class _GatedStore implements CartDraftStore {
  final Completer<void> quoteGate = Completer<void>();
  final List<({String code, int qty, String? note, String? tier})> rows;

  _GatedStore(this.rows);

  @override
  Future<List<({String code, int qty, String? note, String? tier})>>
  load() async {
    return rows;
  }

  @override
  Future<QuoteLevelDraft?> loadQuote() async {
    await quoteGate.future;
    return null;
  }

  @override
  Future<void> replaceAll(
    List<({String code, int qty, String? note, String? tier})> rows,
  ) async {}

  @override
  Future<void> saveQuote(QuoteLevelDraft data) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  test(
    'BL-WAVE F8: close during loadQuote restores 0, no post-close emit',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await seedSupplies(db, CompanyConfig('supplies'));
      final products = ProductRepository(
        db: db,
        company: CompanyConfig('supplies'),
      );
      final p229 = (await products.byCode('229'))!;
      final store = _GatedStore([
        (code: p229.code, qty: 24, note: null, tier: null),
      ]);
      final cart = CartCubit(
        drafts: store,
        products: products,
        saveDebounce: const Duration(milliseconds: 10),
      );
      final restoring = cart.restore();
      await cart.close();
      store.quoteGate.complete();
      expect(await restoring, 0);
    },
  );
}
