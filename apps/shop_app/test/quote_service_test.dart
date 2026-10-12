import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// T9 gates: one transaction (quote + items + outbox), atomic rollback
/// (no orphans on mid-transaction failure), validation before any write.
///
/// CART-SUBMIT (S-15): floor-compliant qtys throughout (229: min 24 ×12,
/// 136: min 3 ×1) + fresh-price money path + soft-delete/vanish/floor guards
/// + stable-id retry dedupe (single row).
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late ProductRepository products;
  late QuoteRepository quotes;
  late QuoteItemRepository items;
  late OutboxService outbox;
  late QuoteService service;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    products = ProductRepository(db: db, company: supplies);
    quotes = QuoteRepository(db: db, company: supplies);
    items = QuoteItemRepository(db: db, company: supplies);
    outbox = OutboxService(db: db, company: supplies);
    service = QuoteService(
      quotes: quotes,
      items: items,
      products: products,
      outbox: outbox,
      company: supplies,
    );
  });

  tearDown(() async => db.close());

  // Floor-compliant: 229 ×24 (min 24, mult 12) + 136 ×3 (min 3, mult 1).
  // Retail: 24*40 + 3*245 = 960 + 735 = 1695.
  // Wholesale: 24*38 + 3*242 = 912 + 726 = 1638.
  Future<List<CartLine>> lines() async {
    final all = await products.all();
    return [
      CartLine(product: all.firstWhere((p) => p.code == '229'), qty: 24),
      CartLine(product: all.firstWhere((p) => p.code == '136'), qty: 3),
    ];
  }

  Future<int> outboxCount() async => (db.select(
    db.syncOutbox,
  )..where((t) => t.companyId.equals('supplies'))).get().then((r) => r.length);

  group('success  single transaction', () {
    test(
      'wholesale: 1 quote (sent, both totals) + 2 items + 1 outbox row',
      () async {
        final id = await service.submitQuote(
          lines: await lines(),
          wholesale: true,
        );

        final q = await quotes.byId(id);
        expect(q, isNotNull);
        expect(q!.status, 'sent');
        expect(q.companyId, 'supplies');
        expect(q.totalRetail, 24 * 40.0 + 3 * 245.0);
        expect(q.totalWholesale, 24 * 38.0 + 3 * 242.0);

        final stored = await items.byQuote(id);
        expect(stored.length, 2);
        expect(stored.map((e) => e.priceSnapshot).toSet(), {38.0, 242.0});
        expect(stored.every((e) => e.companyId == 'supplies'), isTrue);

        final rows = await (db.select(
          db.syncOutbox,
        )..where((t) => t.companyId.equals('supplies'))).get();
        expect(rows.length, 1);
        expect(rows.single.entityType, 'quote');
        expect(rows.single.entityId, id);
        expect(rows.single.status, OutboxStatus.pending);
        // Payload tier value proves the wholesale strategy end-to-end; the
        // payload key-set + total are owned by the MNT-09 contract group +
        // the fresh-money test below (no duplication).
        final payload =
            jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
        expect(payload['tier'], 'wholesale');
      },
    );

    test('retail snapshots retail prices', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      final stored = await items.byQuote(id);
      expect(stored.map((e) => e.priceSnapshot).toSet(), {40.0, 245.0});
    });
  });

  group('CART-SUBMIT fresh-price money path (S-15 G3)', () {
    test(
      'stale CartLine snapshots are ignored  totals/items/payload use fresh rows',
      () async {
        final all = await products.all();
        final fresh229 = all.firstWhere((p) => p.code == '229');
        final fresh136 = all.firstWhere((p) => p.code == '136');
        // Simulate a cart held open across a pull: snapshots carry dead prices.
        final stale = [
          CartLine(
            product: fresh229.copyWith(
              retailPrice: 1.0,
              wholesalePrice: const Value(1.0),
            ),
            qty: 24,
          ),
          CartLine(
            product: fresh136.copyWith(
              retailPrice: 2.0,
              wholesalePrice: const Value(2.0),
            ),
            qty: 3,
          ),
        ];

        final id = await service.submitQuote(lines: stale, wholesale: true);

        final q = (await quotes.byId(id))!;
        expect(q.totalWholesale, 24 * 38.0 + 3 * 242.0);
        expect(q.totalRetail, 24 * 40.0 + 3 * 245.0);

        final stored = await items.byQuote(id);
        expect(stored.map((e) => e.priceSnapshot).toSet(), {38.0, 242.0});

        final rows = await (db.select(
          db.syncOutbox,
        )..where((t) => t.entityId.equals(id))).get();
        final payload =
            jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
        expect(payload['total'], 24 * 38.0 + 3 * 242.0);
        final linePrices = (payload['lines'] as List)
            .map((e) => (e as Map)['price'])
            .toSet();
        expect(linePrices, {38.0, 242.0});
      },
    );
  });

  group('CART-SUBMIT soft-delete block (S-15 G4)', () {
    test(
      'deletedAt row blocks the whole submit, zero writes, codes named',
      () async {
        final p229 = (await products.byCode('229'))!;
        await (db.update(db.products)..where((t) => t.id.equals(p229.id)))
            .write(const ProductsCompanion(deletedAt: Value(1700000000000)));

        await expectLater(
          service.submitQuote(lines: await lines(), wholesale: false),
          throwsA(
            isA<QuoteSoftDeletedException>().having(
              (e) => e.codes,
              'codes',
              contains('229'),
            ),
          ),
        );
        expect(await quotes.all(), isEmpty);
        expect(await outboxCount(), 0);
      },
    );
  });

  group('CART-SUBMIT vanish strip-no-submit (S-15 G5)', () {
    test('unknown code throws vanished with the code, zero writes', () async {
      final real = (await products.all()).first;
      final ghost = [CartLine(product: real.copyWith(code: 'GHOST'), qty: 24)];
      await expectLater(
        service.submitQuote(lines: ghost, wholesale: false),
        throwsA(
          isA<QuoteVanishedException>().having(
            (e) => e.codes,
            'codes',
            contains('GHOST'),
          ),
        ),
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });

    test('mixed cart: vanished line aborts before any write', () async {
      final all = await products.all();
      final real136 = all.firstWhere((p) => p.code == '136');
      final ghost = real136.copyWith(code: 'GHOST');
      await expectLater(
        service.submitQuote(
          lines: [
            CartLine(product: ghost, qty: 3),
            CartLine(product: real136, qty: 3),
          ],
          wholesale: false,
        ),
        throwsA(isA<QuoteVanishedException>()),
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });
  });

  group('CART-SUBMIT floor block (S-15)', () {
    test(
      'below-min qty blocks with code + required floor, zero writes',
      () async {
        final all = await products.all();
        final bad = [
          CartLine(product: all.firstWhere((p) => p.code == '229'), qty: 2),
        ];
        await expectLater(
          service.submitQuote(lines: bad, wholesale: false),
          throwsA(
            isA<QuoteFloorException>()
                .having((e) => e.violations.single.code, 'code', '229')
                .having((e) => e.violations.single.minQty, 'minQty', 24)
                .having((e) => e.violations.single.qtyMultiple, 'multiple', 12),
          ),
        );
        expect(await quotes.all(), isEmpty);
        expect(await outboxCount(), 0);
      },
    );

    test('off-multiple qty blocks even above min', () async {
      final all = await products.all();
      final bad = [
        CartLine(product: all.firstWhere((p) => p.code == '229'), qty: 30),
      ];
      await expectLater(
        service.submitQuote(lines: bad, wholesale: false),
        throwsA(isA<QuoteFloorException>()),
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });
  });

  group('CART-SUBMIT stable-id retry dedupe (S-15 G7)', () {
    test('same quoteId twice → single quotes row, single outbox row', () async {
      final first = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
        quoteId: 'Q-RETRY',
      );
      expect(first, 'Q-RETRY');
      await expectLater(
        service.submitQuote(
          lines: await lines(),
          wholesale: false,
          quoteId: 'Q-RETRY',
        ),
        throwsA(anything),
      );
      expect((await quotes.all()).length, 1);
      expect((await quotes.all()).single.id, 'Q-RETRY');
      expect(await outboxCount(), 1);
    });
  });

  group('payload owner attribution (QUOTES-PULL)', () {
    Future<Map<String, dynamic>> payloadOf(String id) async {
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.entityId.equals(id))).get();
      return jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
    }

    test('payload carries the resolved auth uid', () async {
      final withUid = QuoteService(
        quotes: quotes,
        items: items,
        products: products,
        outbox: outbox,
        company: supplies,
        resolveUid: () async => 'uid-1234',
      );
      final id = await withUid.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      expect((await payloadOf(id))['user_id'], 'uid-1234');
    });

    test(
      'demo/offline session (no resolver) submits ownerless  null uid',
      () async {
        final id = await service.submitQuote(
          lines: await lines(),
          wholesale: false,
        );
        final payload = await payloadOf(id);
        // Key presence is pinned by the MNT-09 contract test; this pins the
        // ownerless VALUE (null uid) for the demo/offline gate.
        expect(payload['user_id'], isNull);
      },
    );
  });

  group('atomicity  failure leaves no orphans', () {
    test('PK clash mid-setup: 0 new quotes, 0 items, 0 outbox rows', () async {
      await db
          .into(db.quotes)
          .insert(
            QuotesCompanion.insert(
              id: 'Q1',
              companyId: 'supplies',
              createdAt: 0,
            ),
          );
      await expectLater(
        service.submitQuote(
          lines: await lines(),
          wholesale: true,
          quoteId: 'Q1',
        ),
        throwsA(anything),
      );
      expect((await quotes.all()).length, 1); // only the pre-inserted draft
      expect(await items.byQuote('Q1'), isEmpty);
      expect(await outboxCount(), 0);
    });
  });

  group('validation  zero writes', () {
    test('empty cart throws', () async {
      await expectLater(
        service.submitQuote(lines: [], wholesale: false),
        throwsArgumentError,
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });

    test('non-positive qty throws', () async {
      final bad = await lines().then(
        (l) => [CartLine(product: l.first.product, qty: 0)],
      );
      await expectLater(
        service.submitQuote(lines: bad, wholesale: false),
        throwsArgumentError,
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });
  });

  // ── MNT-09: the quote push payload contract, pinned EXACTLY ──
  // Cross-language lock: Dart cannot import TS/SQL, so these hardcoded
  // key-sets mirror the payload consumed by BOTH server mirrors —
  //   TS validator: supabase/functions/push_outbox_batch/index.ts
  //     (legacy object path, `body.lines.every(validLine)` → invalid_lines
  //     422; it re-stamps `user_id` from the verified JWT)
  //   SQL writer:   supabase/functions/_sql/canonical/push_create_quote.sql
  //     (note contract + persist; push_create_quote_batch.sql forwards the
  //     same payload verbatim)
  // T2a: lines grew `note`  ALWAYS emitted, null when empty, so the line
  // key-set is stable and the server mirrors see one line shape.
  // SHOP-CLOSE-LOOP: the quote level grew `coupon` (registry CODE  the
  // discount is computed server-side) + `delivery_address`/`delivery_slot`
  // (verbatim strings <=280 chars)  ALWAYS emitted, null when absent, same
  // always-emit rationale.
  // Any added/renamed key on EITHER side must break this test loudly:
  // update all three together, never one.
  group('payload contract (MNT-09)', () {
    test('key-set matches the push contract exactly', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: true,
      );
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.entityId.equals(id))).get();
      final payload =
          jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;

      const contract = {
        'type',
        'quote_id',
        'company_id',
        'user_id', // null here (no resolver)  the KEY is the contract
        'tier',
        'total',
        'coupon', // null here (none applied)  the KEY is the contract
        'delivery_address', // null here (no draft)  the KEY is the contract
        'delivery_slot', // null here (no draft)  the KEY is the contract
        'customer_name', // null here (none typed)  the KEY is the contract (B10-1)
        'customer_phone', // null here (none typed)  the KEY is the contract (B10-1)
        'lines',
      };
      expect(payload.keys.toSet(), contract);

      // Every line carries EXACTLY the contract keys (no more, no less).
      // T2a: `note` is part of the lock  ALWAYS present (null when empty).
      // E4-PERLINE (v17): `tier` joins the lock  ALWAYS a concrete value.
      for (final line in payload['lines'] as List) {
        expect((line as Map).keys.toSet(), const {
          'code',
          'qty',
          'price',
          'note',
          'tier',
        });
      }

      // Routing discriminator VALUE (beyond the key-set): push_outbox_batch
      // answers `unsupported_type` for anything but 'create_quote' —
      // a silent value drift would 422 in production with tests green.
      expect(payload['type'], 'create_quote');
    });

    test(
      'SHOP-CLOSE-LOOP: absent coupon/delivery emit null (keys present, value null)',
      () async {
        final id = await service.submitQuote(
          lines: await lines(),
          wholesale: false,
        );
        final rows = await (db.select(
          db.syncOutbox,
        )..where((t) => t.entityId.equals(id))).get();
        final payload =
            jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
        // JSON null, not absent  the always-emit shape the server mirrors
        // see for every cart (the TS contract passes both, we emit one).
        expect(payload.containsKey('coupon'), isTrue);
        expect(payload['coupon'], isNull);
        expect(payload.containsKey('delivery_address'), isTrue);
        expect(payload['delivery_address'], isNull);
        expect(payload.containsKey('delivery_slot'), isTrue);
        expect(payload['delivery_slot'], isNull);
      },
    );

    test(
      'SHOP-CLOSE-LOOP: applied coupon + delivery draft ride as strings',
      () async {
        final id = await service.submitQuote(
          lines: await lines(),
          wholesale: false,
          couponCode: 'SAVE25',
          deliveryAddress: '١٥ شارع التحرير',
          deliverySlot: 'الأحد صباحا',
        );
        final rows = await (db.select(
          db.syncOutbox,
        )..where((t) => t.entityId.equals(id))).get();
        final payload =
            jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
        expect(payload['coupon'], 'SAVE25');
        expect(payload['delivery_address'], '١٥ شارع التحرير');
        expect(payload['delivery_slot'], 'الأحد صباحا');
      },
    );

    test('note-less lines emit note: null (key present, value null)', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.entityId.equals(id))).get();
      final payload =
          jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
      for (final line in payload['lines'] as List) {
        expect((line as Map).containsKey('note'), isTrue);
        expect(line['note'], isNull);
      }
    });
  });

  // ── SHOP-CLOSE-LOOP: the server's 280-char delivery caps, mirrored ──
  // `delivery_address`/`delivery_slot` longer than 280 are per-row FINAL
  // `invalid_delivery` server-side  the client rejects BEFORE submit
  // (zero writes) naming the field, so an oversized draft never leaves.
  group('delivery 280 cap (SHOP-CLOSE-LOOP)', () {
    test('281-char address blocks, names the field, zero writes', () async {
      await expectLater(
        service.submitQuote(
          lines: await lines(),
          wholesale: false,
          deliveryAddress: 'a' * (maxDeliveryFieldLength + 1),
        ),
        throwsA(
          isA<QuoteDeliveryException>().having((e) => e.fields, 'fields', [
            QuoteDeliveryField.address,
          ]),
        ),
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });

    test('281-char slot blocks, names the field, zero writes', () async {
      await expectLater(
        service.submitQuote(
          lines: await lines(),
          wholesale: false,
          deliverySlot: 'a' * (maxDeliveryFieldLength + 1),
        ),
        throwsA(
          isA<QuoteDeliveryException>().having((e) => e.fields, 'fields', [
            QuoteDeliveryField.slot,
          ]),
        ),
      );
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });

    test('both fields oversized block together', () async {
      await expectLater(
        service.submitQuote(
          lines: await lines(),
          wholesale: false,
          deliveryAddress: 'a' * (maxDeliveryFieldLength + 1),
          deliverySlot: 'a' * (maxDeliveryFieldLength + 1),
        ),
        throwsA(
          isA<QuoteDeliveryException>().having((e) => e.fields, 'fields', [
            QuoteDeliveryField.address,
            QuoteDeliveryField.slot,
          ]),
        ),
      );
      expect(await outboxCount(), 0);
    });

    test('280-char boundary passes and rides the payload verbatim', () async {
      final address = 'a' * maxDeliveryFieldLength;
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
        deliveryAddress: address,
      );
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.entityId.equals(id))).get();
      final payload =
          jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
      expect(payload['delivery_address'], address);
      expect(payload['delivery_slot'], isNull);
    });
  });

  // ── T2a: per-line note round-trip (payload + local item row) ──
  group('per-line note (T2a)', () {
    test('note round-trips into the payload lines verbatim', () async {
      final all = await products.all();
      final noted = [
        CartLine(
          product: all.firstWhere((p) => p.code == '229'),
          qty: 24,
          note: 'تسليم الأحد - Gate 12',
        ),
        CartLine(product: all.firstWhere((p) => p.code == '136'), qty: 3),
      ];
      final id = await service.submitQuote(lines: noted, wholesale: false);

      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.entityId.equals(id))).get();
      final payload =
          jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
      final ls = (payload['lines'] as List).map((e) => e as Map).toList();
      expect(
        ls.firstWhere((l) => l['code'] == '229')['note'],
        'تسليم الأحد - Gate 12',
      );
      // The note-less sibling keeps null  never an empty string.
      expect(ls.firstWhere((l) => l['code'] == '136')['note'], isNull);
    });

    test(
      'note persists on the local quote_items row (receipt source)',
      () async {
        final all = await products.all();
        final id = await service.submitQuote(
          lines: [
            CartLine(
              product: all.firstWhere((p) => p.code == '136'),
              qty: 3,
              note: 'اتصل قبل التسليم',
            ),
          ],
          wholesale: false,
        );
        final stored = await items.byQuote(id);
        expect(stored.single.note, 'اتصل قبل التسليم');
      },
    );

    test('280-char note passes (boundary)', () async {
      final all = await products.all();
      final id = await service.submitQuote(
        lines: [
          CartLine(
            product: all.firstWhere((p) => p.code == '229'),
            qty: 24,
            note: 'a' * CartLine.maxNoteLength,
          ),
        ],
        wholesale: false,
      );
      final stored = await items.byQuote(id);
      expect(stored.single.note, 'a' * CartLine.maxNoteLength);
    });

    test(
      '281-char note cannot be constructed  cap enforced at the model',
      () async {
        // The cap lives in CartLine's constructor (release-safe ArgumentError,
        // not an assert)  an oversized note can never reach the service, so
        // zero writes is guaranteed upstream of submitQuote.
        final all = await products.all();
        expect(
          () => CartLine(
            product: all.firstWhere((p) => p.code == '229'),
            qty: 24,
            note: 'a' * (CartLine.maxNoteLength + 1),
          ),
          throwsArgumentError,
        );
        expect(await quotes.all(), isEmpty);
        expect(await items.all(), isEmpty);
        expect(await outboxCount(), 0);
      },
    );
  });

  group('B11-6: updateQuote (quote-level edit)', () {
    test(
      'writes the 4 text keys optimistically + one update outbox row; money untouched',
      () async {
        final id = await service.submitQuote(
          lines: await lines(),
          wholesale: false,
        );

        await service.updateQuote(
          quoteId: id,
          customerName: ' محمود ',
          customerPhone: '0100',
          deliveryAddress: 'مصر الجديدة',
          deliverySlot: 'بكرة الصبح',
        );

        final q = await quotes.byId(id);
        expect(q!.customerName, 'محمود'); // trimmed
        expect(q.customerPhone, '0100');
        expect(q.deliveryAddress, 'مصر الجديدة');
        expect(q.deliverySlot, 'بكرة الصبح');
        // Money + items untouched (update_quote never rewrites lines).
        expect(q.totalRetail, 24 * 40.0 + 3 * 245.0);
        expect(q.totalWholesale, 24 * 38.0 + 3 * 242.0);
        expect(await items.byQuote(id), hasLength(2));

        final rows = await (db.select(
          db.syncOutbox,
        )..where((t) => t.companyId.equals('supplies'))).get();
        expect(rows, hasLength(2)); // create + update
        final upd = rows.last;
        expect(upd.operation, SyncOperation.update);
        expect(upd.entityId, id);
        final payload = jsonDecode(upd.payloadJson) as Map<String, dynamic>;
        // MNT-09 key-set: always-emitted text keys, null when cleared.
        expect(payload['type'], 'update_quote');
        expect(payload['quote_id'], id);
        expect(payload['customer_name'], 'محمود');
        expect(payload['delivery_slot'], 'بكرة الصبح');
        expect(
          payload.keys,
          containsAll(['customer_phone', 'delivery_address']),
        );
      },
    );

    test('null-clears fields (absent in UI = cleared on server too)', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
        customerName: 'قبل',
      );
      await service.updateQuote(quoteId: id);
      final q = await quotes.byId(id);
      expect(q!.customerName, isNull);
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.companyId.equals('supplies'))).get();
      final payload = jsonDecode(rows.last.payloadJson) as Map<String, dynamic>;
      expect(payload['customer_name'], isNull);
    });

    test('281-char field → ArgumentError, zero writes', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      expect(
        () => service.updateQuote(
          quoteId: id,
          customerName: 'a' * (maxDeliveryFieldLength + 1),
        ),
        throwsArgumentError,
      );
      // Optimistic write never happened; only the submit outbox row exists.
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.companyId.equals('supplies'))).get();
      expect(rows, hasLength(1));
    });
  });
}
