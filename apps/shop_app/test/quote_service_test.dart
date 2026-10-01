import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// T9 gates: one transaction (quote + items + outbox), atomic rollback
/// (no orphans on mid-transaction failure), validation before any write.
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
        quotes: quotes, items: items, products: products, outbox: outbox, company: supplies);
  });

  tearDown(() async => db.close());

  Future<List<CartLine>> lines() async {
    final all = await products.all();
    return [
      CartLine(product: all.firstWhere((p) => p.code == '229'), qty: 2),
      CartLine(product: all.firstWhere((p) => p.code == '136'), qty: 1),
    ];
  }

  Future<int> outboxCount() async =>
      (db.select(db.syncOutbox)..where((t) => t.companyId.equals('supplies'))).get().then(
            (r) => r.length,
          );

  group('success — single transaction', () {
    test('wholesale: 1 quote (sent, both totals) + 2 items + 1 outbox row', () async {
      final id = await service.submitQuote(lines: await lines(), wholesale: true);

      final q = await quotes.byId(id);
      expect(q, isNotNull);
      expect(q!.status, 'sent');
      expect(q.companyId, 'supplies');
      expect(q.totalRetail, 2 * 40.0 + 1 * 245.0);
      expect(q.totalWholesale, 2 * 38.0 + 1 * 242.0);

      final stored = await items.byQuote(id);
      expect(stored.length, 2);
      expect(stored.map((e) => e.priceSnapshot).toSet(), {38.0, 242.0});
      expect(stored.every((e) => e.companyId == 'supplies'), isTrue);

      final rows = await (db.select(db.syncOutbox)
            ..where((t) => t.companyId.equals('supplies')))
          .get();
      expect(rows.length, 1);
      expect(rows.single.entityType, 'quote');
      expect(rows.single.entityId, id);
      expect(rows.single.status, OutboxStatus.pending);
      final payload = jsonDecode(rows.single.payloadJson) as Map<String, dynamic>;
      expect(payload['tier'], 'wholesale');
      expect(payload['total'], 2 * 38.0 + 1 * 242.0);
      expect((payload['lines'] as List).length, 2);
    });

    test('retail snapshots retail prices', () async {
      final id = await service.submitQuote(lines: await lines(), wholesale: false);
      final stored = await items.byQuote(id);
      expect(stored.map((e) => e.priceSnapshot).toSet(), {40.0, 245.0});
    });
  });

  group('payload owner attribution (QUOTES-PULL)', () {
    Future<Map<String, dynamic>> payloadOf(String id) async {
      final rows = await (db.select(db.syncOutbox)
            ..where((t) => t.entityId.equals(id)))
          .get();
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
      final id = await withUid.submitQuote(lines: await lines(), wholesale: false);
      expect((await payloadOf(id))['user_id'], 'uid-1234');
    });

    test('demo/offline session (no resolver) submits ownerless — null uid', () async {
      final id = await service.submitQuote(lines: await lines(), wholesale: false);
      final payload = await payloadOf(id);
      expect(payload.containsKey('user_id'), isTrue);
      expect(payload['user_id'], isNull);
    });
  });

  group('atomicity — failure leaves no orphans', () {
    test('PK clash mid-setup: 0 new quotes, 0 items, 0 outbox rows', () async {
      await db.into(db.quotes).insert(
          QuotesCompanion.insert(id: 'Q1', companyId: 'supplies', createdAt: 0));
      await expectLater(
        service.submitQuote(lines: await lines(), wholesale: true, quoteId: 'Q1'),
        throwsA(anything),
      );
      expect((await quotes.all()).length, 1); // only the pre-inserted draft
      expect(await items.byQuote('Q1'), isEmpty);
      expect(await outboxCount(), 0);
    });
  });

  group('validation — zero writes', () {
    test('empty cart throws', () async {
      await expectLater(service.submitQuote(lines: [], wholesale: false), throwsArgumentError);
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });

    test('non-positive qty throws', () async {
      final bad = await lines().then((l) => [CartLine(product: l.first.product, qty: 0)]);
      await expectLater(
          service.submitQuote(lines: bad, wholesale: false), throwsArgumentError);
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });

    test('unknown product code throws', () async {
      final real = (await products.all()).first;
      final ghost = [CartLine(product: real.copyWith(code: 'GHOST'), qty: 1)];
      await expectLater(
          service.submitQuote(lines: ghost, wholesale: false), throwsStateError);
      expect(await quotes.all(), isEmpty);
      expect(await outboxCount(), 0);
    });
  });
}
