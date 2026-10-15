import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/cart_draft_repository.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/coupon_engine.dart';

/// S-15 G1 (TASK CART-DRAFT) gates: the draft survives process death/restart,
/// restore re-resolves FRESH shelf prices, unknown codes prune silently,
/// the draft dies only after submit success (clear hook), and rapid
/// mutations collapse into ONE debounced write.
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

  /// HYGIENE-F2: fixed `Future.delayed` waits race the (10ms) debounced save on
  /// slow machines. Poll until [done] is satisfied, deadline-bounded  if the
  /// deadline passes, the LAST snapshot is returned and the caller's expect
  /// fails naturally (a slow machine slows the test; it never silently passes).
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

  group('restart persistence (FILE db in systemTemp + close/reopen)', () {
    late Directory tempDir;
    late String dbPath;

    setUp(() {
      // SYNC temp-dir creation: `await Directory.systemTemp.createTemp()`
      // hangs forever inside flutter_tester on this machine (async
      // IO-service stall  same lesson as quote_page_test.dart).
      tempDir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'cart_draft_test_${DateTime.now().microsecondsSinceEpoch}',
      )..createSync(recursive: true);
      dbPath = '${tempDir.path}${Platform.pathSeparator}cart_draft.db';
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows AV race  leave for the OS temp cleaner (cleanup ≠ assert).
      }
    });

    test(
      'draft survives close/reopen; restore re-resolves FRESH prices',
      () async {
        // ── session 1: build a cart, let the debounced save land ──
        final db1 = AppDatabase(NativeDatabase(File(dbPath)));
        await seedSupplies(db1, company);
        final store1 = DriftCartDraftStore(db1);
        final cart1 = CartCubit(
          drafts: store1,
          products: ProductRepository(db: db1, company: company),
          saveDebounce: const Duration(milliseconds: 10),
        );
        cart1.add(byCode('229'));
        cart1.add(byCode('229'));
        final persisted = await pollFor(
          store1.load,
          (lines) => lines.isNotEmpty,
        );
        expect(persisted, hasLength(1));
        expect(persisted.single.code, '229');
        expect(persisted.single.qty, 2);
        expect(persisted.single.note, isNull);
        await cart1.close();
        await db1.close(); // process death

        // ── the shelf repriced while the process was dead (a pull landed) ──
        final db2 = AppDatabase(NativeDatabase(File(dbPath)));
        final store2 = DriftCartDraftStore(db2);
        await (db2.update(db2.products)..where((t) => t.code.equals('229')))
            .write(ProductsCompanion(retailPrice: Value(45.0)));

        // ── session 2: boot restore resolves the CURRENT price, not the stale
        // snapshot the dying process saw ──
        final cart2 = CartCubit(
          drafts: store2,
          products: ProductRepository(db: db2, company: company),
          saveDebounce: const Duration(milliseconds: 10),
        );
        // CATALOG-UX round 3: restore returns the restored count  the boot
        // snackbar's contract (1 line kept here).
        final restored = await cart2.restore();
        expect(restored, 1);
        expect(cart2.state.lines, hasLength(1));
        expect(cart2.state.lines.single.product.code, '229');
        // QA-2 UNFREEZE (2026-10-15, owner-ratified): restore heals
        // out-of-envelope saved qtys (the persisted-invalid bug closed at
        // boot) — the saved 2 on a 24/12 row comes back as 24.
        expect(cart2.state.lines.single.qty, 24);
        expect(cart2.state.lines.single.product.retailPrice, 45.0); // FRESH row
        await cart2.close();
        await db2.close();
      },
    );

    test('v4 → v11 upgrade creates the draft tables and quote note', () async {
      // Simulate a REAL v4 device: current schema minus every later addition
      // (v4-tail cursor, v5 draft table, T2a note column, B10-1 customer
      // columns, B11-1 quote_draft), with drift's version marker
      // (user_version pragma) rewound  so the reopen performs a true
      // v4 → v11 onUpgrade, not onCreate. The v4 path CREATES cart_draft
      // fresh (note included)  the T2b column add is for v5/v6 devices only.
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      await seedSupplies(db1, company);
      await db1.customStatement('DROP TABLE cart_draft');
      await db1.customStatement('DROP TABLE quote_draft');
      await db1.customStatement(
        'ALTER TABLE sync_meta DROP COLUMN last_pull_id',
      );
      await db1.customStatement('ALTER TABLE quote_items DROP COLUMN note');
      // E4-PERLINE (v16): tier joins the rewind (same duplicate-column
      // guard rule  quote_items survives the rewind, so its new column
      // must be stripped like note).
      await db1.customStatement('ALTER TABLE quote_items DROP COLUMN tier');
      // QUOTES-TIER (v17): the quote-level tier joins the rewind (same rule
      //  quotes survives the rewind, so its new column must be stripped).
      await db1.customStatement('ALTER TABLE quotes DROP COLUMN tier');
      await db1.customStatement('ALTER TABLE quotes DROP COLUMN customer_name');
      await db1.customStatement(
        'ALTER TABLE quotes DROP COLUMN customer_phone',
      );
      // B11-6 (v10): delivery texts join the rewind (same duplicate-column
      // guard rule as every addColumn migration).
      await db1.customStatement(
        'ALTER TABLE quotes DROP COLUMN delivery_address',
      );
      await db1.customStatement('ALTER TABLE quotes DROP COLUMN delivery_slot');
      // TINT-CODE (v12): category_code joins the rewind (same rule).
      await db1.customStatement(
        'ALTER TABLE products DROP COLUMN category_code',
      );
      // W3-DATA (v15): options_json joins the rewind (same rule).
      await db1.customStatement(
        'ALTER TABLE products DROP COLUMN options_json',
      );
      // NOTIF N-DATA (v14): the notifications cache table joins the rewind
      // (same duplicate-table guard rule as every createTable migration).
      await db1.customStatement('DROP TABLE notifications');
      await db1.customStatement('PRAGMA user_version = 4');
      await db1.close();

      final db2 = AppDatabase(NativeDatabase(File(dbPath)));
      // Existing rows survived byte-identical; the new table exists.
      expect(await db2.select(db2.cartDraft).get(), isEmpty);
      expect(
        await db2.select(db2.products).get(),
        hasLength(demoSeedProductCount),
      );
      final cart = CartCubit(
        drafts: DriftCartDraftStore(db2),
        products: ProductRepository(db: db2, company: company),
      );
      await cart.restore(); // empty draft restores to an empty cart, no throw
      expect(cart.state.lines, isEmpty);
      await cart.close();
      await db2.close();
    });

    test('unknown codes prune silently  and the table converges', () async {
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      await seedSupplies(db1, company);
      final store = DriftCartDraftStore(db1);
      await store.replaceAll([
        (code: '229', qty: 2, note: null, tier: null),
        (code: 'GONE', qty: 5, note: null, tier: null),
      ]);
      final cart = CartCubit(
        drafts: store,
        products: ProductRepository(db: db1, company: company),
      );
      await cart.restore();
      expect(cart.state.lines.map((l) => l.product.code), ['229']);
      // QA-2 UNFREEZE (2026-10-15, owner-ratified): restore heals
      // out-of-envelope saved qtys — the raw-stored 2 on a 24/12 row
      // comes back as 24.
      expect(cart.state.lines.single.qty, 24);
      // Pruned set re-persisted → the next boot starts from reality.
      final after = await store.load();
      expect(after, hasLength(1));
      expect(after.single.code, '229');
      await cart.close();
      await db1.close();
    });

    test(
      'T2b: note persists with the line and survives close/reopen',
      () async {
        final db1 = AppDatabase(NativeDatabase(File(dbPath)));
        await seedSupplies(db1, company);
        final store1 = DriftCartDraftStore(db1);
        final cart1 = CartCubit(
          drafts: store1,
          products: ProductRepository(db: db1, company: company),
          saveDebounce: const Duration(milliseconds: 10),
        );
        cart1.add(byCode('229'));
        cart1.setNote('229', 'تسليم الأحد');
        final persisted = await pollFor(
          store1.load,
          (lines) => lines.isNotEmpty,
        );
        expect(persisted.single.code, '229');
        expect(persisted.single.qty, 1);
        expect(persisted.single.note, 'تسليم الأحد');
        await cart1.close();
        await db1.close(); // process death

        final db2 = AppDatabase(NativeDatabase(File(dbPath)));
        final cart2 = CartCubit(
          drafts: DriftCartDraftStore(db2),
          products: ProductRepository(db: db2, company: company),
        );
        await cart2.restore();
        // QA-2 UNFREEZE (2026-10-15, owner-ratified): restore heals
        // out-of-envelope saved qtys — the add()-staged 1 on a 24/12 row
        // comes back as 24 (same mechanism as the two pins above).
        expect(cart2.state.lines.single.qty, 24);
        expect(cart2.state.lines.single.note, 'تسليم الأحد');
        await cart2.close();
        await db2.close();
      },
    );

    test(
      'T2b: v6 → v11 upgrade adds cart_draft.note additively; old rows load',
      () async {
        // Simulate a REAL v6 device (T2a shipped it): note column absent from
        // cart_draft, B10-1 customer columns absent from quotes, B11-1
        // quote_draft absent, version marker rewound  the reopen performs a
        // true v6 → v11 onUpgrade, and the pre-note row must load with note
        // null.
        final db1 = AppDatabase(NativeDatabase(File(dbPath)));
        await seedSupplies(db1, company);
        await DriftCartDraftStore(
          db1,
        ).replaceAll([(code: '229', qty: 2, note: null, tier: null)]);
        await db1.customStatement('ALTER TABLE cart_draft DROP COLUMN note');
        // E4-PERLINE (v16): BOTH tier columns join the rewind (same
        // duplicate-column guard rule as every addColumn migration).
        await db1.customStatement('ALTER TABLE cart_draft DROP COLUMN tier');
        await db1.customStatement('ALTER TABLE quote_items DROP COLUMN tier');
        // QUOTES-TIER (v17): the quote-level tier joins the rewind (same
        // duplicate-column guard rule  quotes survives the rewind).
        await db1.customStatement('ALTER TABLE quotes DROP COLUMN tier');
        await db1.customStatement(
          'ALTER TABLE quotes DROP COLUMN customer_name',
        );
        await db1.customStatement(
          'ALTER TABLE quotes DROP COLUMN customer_phone',
        );
        await db1.customStatement(
          'ALTER TABLE quotes DROP COLUMN delivery_address',
        );
        await db1.customStatement(
          'ALTER TABLE quotes DROP COLUMN delivery_slot',
        );
        await db1.customStatement('DROP TABLE quote_draft');
        // TINT-CODE (v12): category_code joins the rewind (same rule).
        await db1.customStatement(
          'ALTER TABLE products DROP COLUMN category_code',
        );
        // W3-DATA (v15): options_json joins the rewind (same rule).
        await db1.customStatement(
          'ALTER TABLE products DROP COLUMN options_json',
        );
        // NOTIF N-DATA (v14): the notifications cache table joins the rewind
        // (same duplicate-table guard rule as every createTable migration).
        await db1.customStatement('DROP TABLE notifications');
        await db1.customStatement('PRAGMA user_version = 6');
        await db1.close();

        final db2 = AppDatabase(NativeDatabase(File(dbPath)));
        final rows = await db2.select(db2.cartDraft).get();
        expect(rows, hasLength(1));
        expect(rows.single.code, '229');
        expect(rows.single.qty, 2);
        expect(rows.single.note, isNull);
        final cart = CartCubit(
          drafts: DriftCartDraftStore(db2),
          products: ProductRepository(db: db2, company: company),
        );
        await cart.restore();
        expect(cart.state.lines.single.note, isNull);
        await cart.close();
        await db2.close();
      },
    );

    test(
      'B11-1: quote-level draft (coupon/delivery/customer) survives close/reopen',
      () async {
        // ── session 1: fill the quote-level fields + one line ──
        final db1 = AppDatabase(NativeDatabase(File(dbPath)));
        await seedSupplies(db1, company);
        final store1 = DriftCartDraftStore(db1);
        final cart1 = CartCubit(
          drafts: store1,
          products: ProductRepository(db: db1, company: company),
          couponCatalog: () async => const [
            CouponDefinition(code: 'SAVE25', kind: CouponKind.fixed, value: 25),
          ],
          saveDebounce: const Duration(milliseconds: 10),
        );
        cart1.add(byCode('229'));
        await cart1.applyCoupon('SAVE25');
        cart1.setDelivery(address: 'مدينة نصر', slotNote: 'بعد 5');
        cart1.setCustomer(name: 'أحمد', phone: '01000000000');
        // One debounced timer writes BOTH tables  the quote row is the
        // laggard signal that the save fired.
        await pollFor(store1.loadQuote, (q) => q != null);
        await cart1.close();
        await db1.close();

        // ── session 2: restore brings EVERYTHING back (coupon re-resolves) ──
        final db2 = AppDatabase(NativeDatabase(File(dbPath)));
        final cart2 = CartCubit(
          drafts: DriftCartDraftStore(db2),
          products: ProductRepository(db: db2, company: company),
          couponCatalog: () async => const [
            CouponDefinition(code: 'SAVE25', kind: CouponKind.fixed, value: 25),
          ],
          saveDebounce: const Duration(milliseconds: 10),
        );
        await cart2.restore();
        expect(cart2.state.lines, hasLength(1));
        expect(cart2.state.coupon?.code, 'SAVE25');
        expect(cart2.state.deliveryAddress, 'مدينة نصر');
        expect(cart2.state.deliverySlotNote, 'بعد 5');
        expect(cart2.state.customerName, 'أحمد');
        expect(cart2.state.customerPhone, '01000000000');
        await cart2.close();

        // ── clear() deletes the quote-level row too (post-submit path) ──
        final db3 = AppDatabase(NativeDatabase(File(dbPath)));
        final store3 = DriftCartDraftStore(db3);
        final cart3 = CartCubit(
          drafts: store3,
          products: ProductRepository(db: db3, company: company),
          saveDebounce: const Duration(milliseconds: 10),
        );
        await cart3.restore();
        cart3.clear();
        // clear() deletes via an unawaited async hook  poll until it lands.
        final remaining = await pollFor(store3.loadQuote, (q) => q == null);
        expect(remaining, isNull);
        await cart3.close();
        await db3.close();
      },
    );

    test(
      'B11-1: coupon restore degrades silently when the catalog rejects it',
      () async {
        final db1 = AppDatabase(NativeDatabase(File(dbPath)));
        await seedSupplies(db1, company);
        final store1 = DriftCartDraftStore(db1);
        // Persist a quote draft whose coupon code no longer exists.
        await store1.saveQuote((
          couponCode: 'GONE',
          deliveryAddress: 'مدينة نصر',
          deliverySlotNote: null,
          customerName: 'أحمد',
          customerPhone: null,
        ));
        await db1.close();

        final db2 = AppDatabase(NativeDatabase(File(dbPath)));
        final cart2 = CartCubit(
          drafts: DriftCartDraftStore(db2),
          products: ProductRepository(db: db2, company: company),
          couponCatalog: () async => const [], // catalog knows nothing
          saveDebounce: const Duration(milliseconds: 10),
        );
        await cart2.restore(); // must not throw
        expect(cart2.state.coupon, isNull); // coupon dropped
        expect(cart2.state.deliveryAddress, 'مدينة نصر'); // rest survived
        expect(cart2.state.customerName, 'أحمد');
        await cart2.close();
        await db2.close();
      },
    );
  });

  group('clear-on-submit (draft dies ONLY after submit success)', () {
    test(
      'clear() deletes persisted rows immediately (not debounced)',
      () async {
        final store = DriftCartDraftStore(db);
        final cart = CartCubit(
          drafts: store,
          products: products,
          saveDebounce: const Duration(milliseconds: 10),
        );
        cart.add(byCode('229'));
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(await store.load(), isNotEmpty);
        // quote_page._send calls cart.clear() ONLY after submitQuote returns —
        // every failure handler (vanished/soft-deleted/floor) skips it. The
        // draft-delete hook lives inside clear(); the submit path is unchanged.
        cart.clear();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(await store.load(), isEmpty);
        expect(cart.state.lines, isEmpty);
        await cart.close();
      },
    );

    test('submit failure keeps the draft (clear is never reached)', () async {
      final store = DriftCartDraftStore(db);
      final cart = CartCubit(
        drafts: store,
        products: products,
        saveDebounce: const Duration(milliseconds: 10),
      );
      cart.add(byCode('229'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      // No clear()  a throwing submit (soft-deleted/floor/network) leaves
      // the draft intact so the user can retry or edit.
      final after = await store.load();
      expect(after, hasLength(1));
      expect(after.single.code, '229');
      expect(after.single.qty, 1);
      await cart.close();
    });
  });

  group('debounce collapse', () {
    test('N rapid mutations collapse into ONE replaceAll write', () async {
      final store = CountingDraftStore();
      final cart = CartCubit(
        drafts: store,
        saveDebounce: const Duration(milliseconds: 25),
      );
      cart.add(byCode('229'));
      cart.add(byCode('229'));
      cart.setQty('229', 7);
      cart.remove('229');
      cart.add(byCode('136'));
      // Inside the window: nothing written yet.
      expect(store.saves, 0);
      await Future<void>.delayed(const Duration(milliseconds: 90));
      // Exactly one collapsed write carrying the FINAL cart state.
      expect(store.saves, 1);
      expect(store.last, hasLength(1));
      expect(store.last.single.code, '136');
      expect(store.last.single.qty, 1);
      expect(store.last.single.note, isNull);
      await cart.close();
    });

    test('clear() cancels a pending save (no post-clear write)', () async {
      final store = CountingDraftStore();
      final cart = CartCubit(
        drafts: store,
        saveDebounce: const Duration(milliseconds: 25),
      );
      cart.add(byCode('229'));
      cart.clear();
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(store.saves, 0); // cancelled, never fired
      expect(store.clears, 1);
      expect(store.last, isEmpty);
      await cart.close();
    });
  });
}

/// Counts persistence calls without a database  the collapse assertions are
/// about HOW OFTEN the cubit writes, not what Drift does with the write.
class CountingDraftStore implements CartDraftStore {
  int saves = 0;

  /// B11-1: quote-level writes counted SEPARATELY  the collapse assertions
  /// are about line-table writes; the quote snapshot rides the same timer.
  int quoteSaves = 0;
  int clears = 0;
  List<({String code, int qty, String? note, String? tier})> last =
      const [];
  QuoteLevelDraft? lastQuote;

  @override
  Future<List<({String code, int qty, String? note, String? tier})>>
  load() async => last;

  @override
  Future<void> replaceAll(
    List<({String code, int qty, String? note, String? tier})> rows,
  ) async {
    saves++;
    last = rows;
  }

  @override
  Future<QuoteLevelDraft?> loadQuote() async => lastQuote;

  @override
  Future<void> saveQuote(QuoteLevelDraft data) async {
    quoteSaves++;
    lastQuote = data;
  }

  @override
  Future<void> clear() async {
    clears++;
    last = const [];
    lastQuote = null;
  }
}
