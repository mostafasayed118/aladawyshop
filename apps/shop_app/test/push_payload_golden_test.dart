import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/services/cart_line.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// CONTRACT push_outbox_batch v17  cross-reference
/// supabase/functions/push_outbox_batch/index.ts; a change here MUST
/// ship with the TS contract update + version bump in the SAME commit
/// (AGENTS.md three-places rule).
///
/// GOLDEN fixture: the shop outbox push payload is built by the REAL builder
/// (QuoteService → outbox.enqueue; the payload `jsonEncode` lives at
/// apps/shop_app/lib/features/quote/services/quote_service.dart:227-260 for
/// `create_quote` and :336-348 for `update_quote`). A FULLY-POPULATED sample
/// is pinned EXACTLY: the key set (no extra, no missing), the snake_case
/// names, the value TYPES, and the ONE-total convention (AGENTS.md known
/// deviation: the client payload carries ONE total  the chosen tier's —
/// never a total_retail/total_wholesale pair; the server owns the delivery
/// fee and recomputes the discount). Drift runs on NativeDatabase.memory()
/// with the real supplies seed, so the golden values are the seeded money
/// path (229 wholesale 38 ×24 + 136 wholesale 242 ×3 = 1638.0).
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

  // Floor-compliant golden cart: 229 ×24 (min 24, mult 12) + 136 ×3.
  Future<List<CartLine>> lines() async {
    final all = await products.all();
    return [
      CartLine(
        product: all.firstWhere((p) => p.code == '229'),
        qty: 24,
        note: 'تسليم الأحد - Gate 12',
      ),
      CartLine(product: all.firstWhere((p) => p.code == '136'), qty: 3),
    ];
  }

  Future<Map<String, dynamic>> newestPayload() async {
    // ROWID-pinned, NOT `rows.last`: since the 2026-11-06 entity index
    // (sync_outbox_entity_idx) SQLite may satisfy an unordered
    // `WHERE company_id = ?` scan through EITHER outbox index, so the bare
    // result order is no longer insertion order. rowid IS insertion order
    // for this table (TEXT primary key = a separate unique index), which is
    // exactly "the payload just enqueued".
    final row = await db
        .customSelect(
          'SELECT payload_json FROM sync_outbox WHERE company_id = ? '
          'ORDER BY rowid DESC LIMIT 1',
          variables: [Variable.withString('supplies')],
        )
        .getSingle();
    return jsonDecode(row.data['payload_json'] as String)
        as Map<String, dynamic>;
  }

  // The wire format the TS validator + SQL writer match verbatim:
  // lowercase snake_case tokens only (coupon codes ride as VALUES, not keys).
  final snakeCase = RegExp(r'^[a-z][a-z0-9]*(_[a-z][a-z0-9]*)*$');

  group('create_quote golden  fully populated (v16)', () {
    test('exact key set, snake_case names, value types, ONE total', () async {
      final populated = QuoteService(
        quotes: quotes,
        items: items,
        products: products,
        outbox: outbox,
        company: supplies,
        resolveUid: () async => 'uid-golden-1',
      );
      final id = await populated.submitQuote(
        lines: await lines(),
        wholesale: true,
        couponCode: 'SAVE25',
        deliveryAddress: '١٥ شارع التحرير',
        deliverySlot: 'الأحد صباحا',
        customerName: 'محمود',
        customerPhone: '01000000000',
      );

      final payload = await newestPayload();

      // EXACT key set  no extra, no missing (order is irrelevant on the
      // wire; the SET is the contract).
      expect(payload.keys.toSet(), const {
        'type',
        'quote_id',
        'company_id',
        'user_id',
        'tier',
        'total',
        'coupon',
        'delivery_address',
        'delivery_slot',
        'customer_name',
        'customer_phone',
        'lines',
      });

      // snake_case names  every key on the wire.
      for (final k in payload.keys) {
        expect(
          snakeCase.hasMatch(k),
          isTrue,
          reason: 'payload key "$k" is not snake_case',
        );
      }

      // Value TYPES (jsonDecode: int/double/String/bool/null/List/Map).
      expect(
        payload['type'],
        isA<String>().having((v) => v, 'value', 'create_quote'),
      );
      expect(payload['quote_id'], isA<String>());
      expect(
        payload['company_id'],
        isA<String>().having((v) => v, 'value', 'supplies'),
      );
      expect(
        payload['user_id'],
        isA<String>().having((v) => v, 'value', 'uid-golden-1'),
      );
      expect(
        payload['tier'],
        isA<String>().having((v) => v, 'value', 'wholesale'),
      );
      expect(payload['total'], isA<num>().having((v) => v, 'value', 1638.0));
      expect(
        payload['coupon'],
        isA<String>().having((v) => v, 'value', 'SAVE25'),
      );
      expect(payload['delivery_address'], isA<String>());
      expect(payload['delivery_slot'], isA<String>());
      expect(payload['customer_name'], isA<String>());
      expect(payload['customer_phone'], isA<String>());
      expect(
        payload['lines'],
        isA<List<dynamic>>().having((v) => v.length, 'length', 2),
      );

      // ONE-TOTAL convention (AGENTS.md known deviation): exactly one total
      // key  the CHOSEN tier's total. No total_retail/total_wholesale pair
      // and no client-stamped delivery_fee ever ride the wire (the server
      // owns the fee + computes the discount).
      expect(
        payload.keys.where((k) => k.toLowerCase().contains('total')).toList(),
        ['total'],
      );
      expect(payload.containsKey('total_retail'), isFalse);
      expect(payload.containsKey('total_wholesale'), isFalse);
      expect(payload.containsKey('delivery_fee'), isFalse);

      // Each line: EXACT key set + types. `note` is ALWAYS emitted (null
      // when empty  MNT-09), so the golden shows both shapes: a noted line
      // (String) and a note-less sibling (JSON null). E4-PERLINE (v17):
      // `tier` joins the always-emit key-set with a CONCRETE value.
      const lineKeys = {'code', 'qty', 'price', 'note', 'tier'};
      final ls = payload['lines'] as List;
      for (final line in ls) {
        expect((line as Map).keys.toSet(), lineKeys);
        for (final k in line.keys.cast<String>()) {
          expect(
            snakeCase.hasMatch(k),
            isTrue,
            reason: 'line key "$k" is not snake_case',
          );
        }
        expect(line['code'], isA<String>());
        expect(line['qty'], isA<int>());
        expect(line['price'], isA<num>());
      }
      final l229 = ls.firstWhere((l) => (l as Map)['code'] == '229') as Map;
      final l136 = ls.firstWhere((l) => (l as Map)['code'] == '136') as Map;
      expect(l229['qty'], 24);
      expect(l229['price'], 38.0);
      expect(
        l229['note'],
        isA<String>().having((v) => v, 'value', 'تسليم الأحد - Gate 12'),
      );
      expect(l136['qty'], 3);
      expect(l136['price'], 242.0);
      expect(l136.containsKey('note'), isTrue);
      expect(l136['note'], isNull);

      // The outbox row carries the payload under the SAME entity id.
      final rows = await (db.select(
        db.syncOutbox,
      )..where((t) => t.entityId.equals(id))).get();
      expect(rows, hasLength(1));
      expect(rows.single.entityType, 'quote');
    });

    test('quote_id in the payload == the quotes-row id (dedupe key)', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      final payload = await newestPayload();
      expect(payload['quote_id'], id);
      expect((await quotes.byId(id))!.id, id);
    });

    test(
      'v17: every line ALWAYS emits a CONCRETE tier (the default)',
      () async {
        // E4-PERLINE (v17): the per-line `tier` key is ALWAYS emitted with a
        // concrete value (B4)  until lines carry their own stamp, the value
        // is the quote-level default. Both default carts pinned.
        await service.submitQuote(lines: await lines(), wholesale: true);
        final wholesalePayload = await newestPayload();
        for (final line in wholesalePayload['lines'] as List) {
          expect((line as Map)['tier'], 'wholesale');
        }

        await service.submitQuote(lines: await lines(), wholesale: false);
        final retailPayload = await newestPayload();
        for (final line in retailPayload['lines'] as List) {
          expect((line as Map)['tier'], 'retail');
        }
      },
    );
  });

  group('update_quote golden  v16 quote-level edit', () {
    test('exact key set, snake_case, types, create-only keys ABSENT', () async {
      final populated = QuoteService(
        quotes: quotes,
        items: items,
        products: products,
        outbox: outbox,
        company: supplies,
        resolveUid: () async => 'uid-golden-2',
      );
      final id = await populated.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      await populated.updateQuote(
        quoteId: id,
        customerName: 'محمود',
        customerPhone: '01000000000',
        deliveryAddress: 'مصر الجديدة',
        deliverySlot: 'بكرة الصبح',
      );

      final payload = await newestPayload();

      // v16 key set: quote-level text fields ONLY.
      expect(payload.keys.toSet(), const {
        'type',
        'quote_id',
        'company_id',
        'user_id',
        'customer_name',
        'customer_phone',
        'delivery_address',
        'delivery_slot',
      });

      for (final k in payload.keys) {
        expect(
          snakeCase.hasMatch(k),
          isTrue,
          reason: 'payload key "$k" is not snake_case',
        );
        expect(
          payload[k],
          isA<String>(),
          reason: 'update_quote value for "$k" must be a String',
        );
      }

      expect(payload['type'], 'update_quote');
      expect(payload['quote_id'], id);
      expect(payload['company_id'], 'supplies');
      expect(payload['user_id'], 'uid-golden-2');

      // v16: tier/total/lines/coupon are CREATE-ONLY keys  an update body
      // never carries them (the money is frozen; line edits go through the
      // reorder flow).
      expect(
        payload.keys.toSet().intersection(const {
          'tier',
          'total',
          'lines',
          'coupon',
        }),
        isEmpty,
      );
    });

    test('null-cleared fields keep the key with a JSON null value', () async {
      final id = await service.submitQuote(
        lines: await lines(),
        wholesale: false,
      );
      await service.updateQuote(quoteId: id);
      final payload = await newestPayload();
      for (final k in const [
        'customer_name',
        'customer_phone',
        'delivery_address',
        'delivery_slot',
      ]) {
        expect(payload.containsKey(k), isTrue, reason: '$k must be emitted');
        expect(payload[k], isNull);
      }
    });
  });
}
