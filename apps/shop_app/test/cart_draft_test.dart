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

  group('restart persistence (FILE db in systemTemp + close/reopen)', () {
    late Directory tempDir;
    late String dbPath;

    setUp(() {
      // SYNC temp-dir creation: `await Directory.systemTemp.createTemp()`
      // hangs forever inside flutter_tester on this machine (async
      // IO-service stall — same lesson as quote_page_test.dart).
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
        // Windows AV race — leave for the OS temp cleaner (cleanup ≠ assert).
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
        await Future<void>.delayed(const Duration(milliseconds: 80));
        final persisted = await store1.load();
        expect(persisted, hasLength(1));
        expect(persisted.single.code, '229');
        expect(persisted.single.qty, 2);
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
        await cart2.restore();
        expect(cart2.state.lines, hasLength(1));
        expect(cart2.state.lines.single.product.code, '229');
        expect(cart2.state.lines.single.qty, 2);
        expect(cart2.state.lines.single.product.retailPrice, 45.0); // FRESH row
        await cart2.close();
        await db2.close();
      },
    );

    test('v4 → v5 upgrade creates the draft table additively', () async {
      // Simulate a REAL v4 device: current schema minus the two v5/v4-tail
      // pieces, with drift's version marker (user_version pragma) rewound —
      // so the reopen performs a true v4 → v5 onUpgrade, not onCreate.
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      await seedSupplies(db1, company);
      await db1.customStatement('DROP TABLE cart_draft');
      await db1.customStatement(
        'ALTER TABLE sync_meta DROP COLUMN last_pull_id',
      );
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

    test('unknown codes prune silently — and the table converges', () async {
      final db1 = AppDatabase(NativeDatabase(File(dbPath)));
      await seedSupplies(db1, company);
      final store = DriftCartDraftStore(db1);
      await store.replaceAll([(code: '229', qty: 2), (code: 'GONE', qty: 5)]);
      final cart = CartCubit(
        drafts: store,
        products: ProductRepository(db: db1, company: company),
      );
      await cart.restore();
      expect(cart.state.lines.map((l) => l.product.code), ['229']);
      expect(cart.state.lines.single.qty, 2);
      // Pruned set re-persisted → the next boot starts from reality.
      final after = await store.load();
      expect(after, hasLength(1));
      expect(after.single.code, '229');
      await cart.close();
      await db1.close();
    });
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
      // No clear() — a throwing submit (soft-deleted/floor/network) leaves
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

/// Counts persistence calls without a database — the collapse assertions are
/// about HOW OFTEN the cubit writes, not what Drift does with the write.
class CountingDraftStore implements CartDraftStore {
  int saves = 0;
  int clears = 0;
  List<({String code, int qty})> last = const [];

  @override
  Future<List<({String code, int qty})>> load() async => last;

  @override
  Future<void> replaceAll(List<({String code, int qty})> rows) async {
    saves++;
    last = rows;
  }

  @override
  Future<void> clear() async {
    clears++;
    last = const [];
  }
}
