import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// E4-PERLINE (COMMIT 3) additive gates: the line's tier stamp is copied
/// CONCRETELY at add time (B3), a merge NEVER reprices an existing stamp,
/// a stamped line survives a global tier flip, setTier flips exactly one
/// line (note-style), and the draft tier round-trips (unknown/NULL wire
/// strings restore unstamped = follow the strategy).
void main() {
  final company = CompanyConfig('supplies');
  late AppDatabase db;
  late ProductRepository products;
  late List<Product> shelf;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, company);
    products = ProductRepository(db: db, company: company);
    shelf = await products.all();
  });

  tearDown(() async {
    await db.close();
  });

  Product byCode(String code) => shelf.firstWhere((p) => p.code == code);

  /// The pricing asserts need the two strategies to DISAGREE on this row
  /// (a true dual-priced item: wholesale strictly below retail).
  Product dualPriced() => shelf.firstWhere(
    (p) => p.wholesalePrice != null && p.wholesalePrice! < p.retailPrice,
  );

  /// HYGIENE-F2: poll instead of a fixed wait  a slow machine slows the
  /// test, it never silently passes (deadline-bounded, cart_draft precedent).
  Future<T> pollFor<T>(
    Future<T> Function() probe,
    bool Function(T) done, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final deadline = DateTime.now().add(timeout);
    var value = await probe();
    while (!done(value) && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      value = await probe();
    }
    return value;
  }

  group('E4-PERLINE: the line tier stamp', () {
    test('add() stamps the passed tier; a merge KEEPS the stamp', () async {
      final cart = CartCubit(drafts: DriftCartDraftStore(db));
      // CREATE under the (global) wholesale tier  the stamp is concrete.
      cart.add(dualPriced(), tier: QuoteTier.wholesale);
      expect(cart.state.lines.single.tier, QuoteTier.wholesale);
      // Qty-bump MERGE without a tier  the existing stamp survives.
      cart.add(dualPriced());
      expect(cart.state.lines.single.tier, QuoteTier.wholesale);
      expect(cart.state.lines.single.qty, 2);
      // addQty merge passes a DIFFERENT tier  still keeps the stamp.
      cart.addQty(dualPriced(), 1, tier: QuoteTier.retail);
      expect(cart.state.lines.single.tier, QuoteTier.wholesale);
      await cart.close();
    });

    test(
      'a stamped line survives a global flip (stamp never repriced)',
      () async {
        final cart = CartCubit(drafts: DriftCartDraftStore(db));
        // Stamped under the wholesale global...
        cart.add(dualPriced(), tier: QuoteTier.wholesale);
        // ...the global flips to retail (a NEW line stamps the new tier)...
        final other = byCode(
          shelf.firstWhere((p) => p.code != dualPriced().code).code,
        );
        cart.add(other, tier: QuoteTier.retail);
        // ...and the FIRST line keeps its own stamp + ITS pricing: the passed
        // (global retail) strategy must NOT reprice a wholesale-stamped line.
        final stamped = cart.state.lines.first;
        expect(stamped.tier, QuoteTier.wholesale);
        expect(
          stamped.total(RetailStrategy()),
          WholesaleStrategy().price(dualPriced()) * stamped.qty,
        );
        // setQty / setNote keep the tier too (note-precedent).
        cart.setQty(dualPriced().code, 5);
        cart.setNote(dualPriced().code, 'hello');
        expect(cart.state.lines.first.tier, QuoteTier.wholesale);
        await cart.close();
      },
    );

    test('setTier flips exactly ONE line; unknown code is a no-op', () async {
      final cart = CartCubit(drafts: DriftCartDraftStore(db));
      cart.add(dualPriced(), tier: QuoteTier.retail);
      final other = byCode(
        shelf.firstWhere((p) => p.code != dualPriced().code).code,
      );
      cart.add(other, tier: QuoteTier.retail);
      cart.setTier(dualPriced().code, QuoteTier.wholesale);
      expect(cart.state.lines.first.tier, QuoteTier.wholesale);
      expect(cart.state.lines.last.tier, QuoteTier.retail);
      cart.setTier('no-such-code', QuoteTier.retail);
      expect(cart.state.lines.first.tier, QuoteTier.wholesale);
      await cart.close();
    });
  });

  group('E4-PERLINE: the draft tier round-trip', () {
    test('stamp saves as its wire string and restores as the enum', () async {
      final store = DriftCartDraftStore(db);
      final cart1 = CartCubit(
        drafts: store,
        saveDebounce: const Duration(milliseconds: 10),
      );
      cart1.add(dualPriced(), tier: QuoteTier.wholesale);
      final persisted = await pollFor(store.load, (rows) => rows.isNotEmpty);
      expect(persisted.single.tier, 'wholesale'); // the wire/DB token
      await cart1.close();

      // A "new process" restores the SAME rows  the stamp comes back.
      final cart2 = CartCubit(
        drafts: store,
        products: products,
        saveDebounce: const Duration(milliseconds: 10),
      );
      expect(await cart2.restore(), 1);
      expect(cart2.state.lines.single.tier, QuoteTier.wholesale);
      await cart2.close();
    });

    test(
      'restore: unknown or NULL tier falls back to unstamped (null)',
      () async {
        final store = DriftCartDraftStore(db);
        final other = byCode(
          shelf.firstWhere((p) => p.code != dualPriced().code).code,
        );
        await store.replaceAll([
          (code: dualPriced().code, qty: 1, note: null, tier: 'bogus'),
          (code: other.code, qty: 1, note: null, tier: null),
        ]);
        final cart = CartCubit(drafts: store, products: products);
        expect(await cart.restore(), 2);
        // Both lines restore UNSTAMPED  pricing follows the strategy (the
        // legacy behavior), never a made-up tier from a malformed string.
        expect(cart.state.lines.first.tier, isNull);
        expect(cart.state.lines.last.tier, isNull);
        await cart.close();
      },
    );
  });
}
