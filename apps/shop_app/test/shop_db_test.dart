import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';

/// T7 gates: tenant isolation per table, demo seed parity, price integrity,
/// sync-link columns, and the company_id checklist question answered in code:
/// every query below filters `company_id` BY CONSTRUCTION (repos take
/// CompanyConfig) — a `pack` row must never surface through any repository.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  late ProductRepository products;
  late QuoteRepository quotes;
  late QuoteItemRepository items;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    products = ProductRepository(db: db, company: supplies);
    quotes = QuoteRepository(db: db, company: supplies);
    items = QuoteItemRepository(db: db, company: supplies);
    await seedSupplies(db, supplies);
  });

  tearDown(() async => db.close());

  Future<void> insertPackProduct() => db.into(db.products).insert(
        ProductsCompanion.insert(
          id: 'pack-row',
          companyId: 'pack',
          code: '59', // same store code, other tenant
          nameAr: 'x',
          nameEn: 'x',
          category: 'لواصق',
          retailPrice: 1,
          unit: 'قطعة',
        ),
      );

  group('seed parity (8 frozen-demo rows + 40 synthetic)', () {
    test('48 products, 8 per category, all supplies', () async {
      expect(await products.count(), demoSeedProductCount);
      expect(demoSeedProductCount, 48);
      final all = await products.all();
      expect(all.length, 48);
      expect(all.map((p) => p.companyId).toSet(), {'supplies'});
      expect(all.map((p) => p.category).toSet().length, 6);
      for (final c in all.map((p) => p.category).toSet()) {
        expect(all.where((p) => p.category == c).length, 8, reason: c);
      }
      expect(all.where((p) => p.bestSeller).length, 10);
      // UNIQUE(company_id, code) holds across the whole shelf.
      expect(all.map((p) => p.code).toSet().length, 48);
      // Sync-link columns stay null until the first sync.
      expect(all.every((p) => p.serverId == null && p.serverUpdatedAt == null && p.deletedAt == null),
          isTrue);
    });

    test('seed is idempotent', () async {
      expect(await seedSupplies(db, supplies), 0);
      expect(await products.count(), demoSeedProductCount);
    });
  });

  group('price integrity (retail/wholesale, same store code)', () {
    test('retail > 0; wholesale null or 0 < w <= retail', () async {
      for (final p in await products.all()) {
        expect(p.retailPrice, greaterThan(0), reason: p.code);
        if (p.wholesalePrice != null) {
          expect(p.wholesalePrice, greaterThan(0), reason: p.code);
          expect(p.wholesalePrice, lessThanOrEqualTo(p.retailPrice), reason: p.code);
        }
      }
    });
  });

  group('isolation — pack rows invisible everywhere', () {
    test('products: all/count/byCategory/byCode ignore pack', () async {
      await insertPackProduct();
      expect(await products.count(), demoSeedProductCount);
      expect((await products.all()).any((p) => p.id == 'pack-row'), isFalse);
      expect(await products.byCategory('لواصق'), hasLength(8));
      expect((await products.byCode('59'))?.companyId, 'supplies');
    });

    test('(company, code) unique per tenant, reusable across tenants', () async {
      await expectLater(
        db.into(db.products).insert(ProductsCompanion.insert(
          id: 'dup',
          companyId: 'supplies',
          code: '59',
          nameAr: 'x',
          nameEn: 'x',
          category: 'لواصق',
          retailPrice: 1,
          unit: 'قطعة',
        )),
        throwsA(anything),
      );
      await insertPackProduct(); // same code, other tenant: fine
      expect(await products.byCode('59'), isNotNull);
    });

    test('quotes + items: pack quote invisible, items scoped by quote', () async {
      final qid = await quotes.createDraft();
      await items.add(quoteId: qid, productId: 'p1', qty: 2, priceSnapshot: 35);
      await db.into(db.quotes).insert(QuotesCompanion.insert(
        id: 'pack-q',
        companyId: 'pack',
        createdAt: 0,
      ));
      await db.into(db.quoteItems).insert(QuoteItemsCompanion.insert(
        id: 'pack-i',
        companyId: 'pack',
        quoteId: 'pack-q',
        productId: 'p1',
        priceSnapshot: 1,
      ));

      expect((await quotes.all()).map((q) => q.id), [qid]);
      expect(await quotes.byId('pack-q'), isNull);
      expect((await items.byQuote(qid)).length, 1);
      expect(await items.byQuote('pack-q'), isEmpty);
    });
  });

  group('sync-link columns (sync-design.md §4/§6)', () {
    test('products/quotes carry nullable server_id/server_updated_at/deleted_at', () async {
      final p = (await products.byCode('59'))!;
      expect(p.serverId, isNull);
      expect(p.serverUpdatedAt, isNull);
      expect(p.deletedAt, isNull);

      await (db.update(db.products)..where((t) => t.id.equals(p.id))).write(
        ProductsCompanion(
          serverId: const Value('srv-1'),
          serverUpdatedAt: const Value(1700000000000),
          deletedAt: const Value(1700000000001),
        ),
      );
      final re = (await products.byCode('59'))!;
      expect(re.serverId, 'srv-1');
      expect(re.serverUpdatedAt, 1700000000000);
      expect(re.deletedAt, 1700000000001);

      final qid = await quotes.createDraft();
      final q = (await quotes.byId(qid))!;
      expect(q.serverId, isNull);
      expect(q.status, 'draft');
    });
  });

  group('union proof — outbox works on the same connection', () {
    test('OutboxService enqueues against AppDatabase via SyncSchemaDb', () async {
      final outbox = OutboxService(db: db, company: supplies);
      await outbox.enqueue(
        entityType: 'quote',
        entityId: 'q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );
      expect(await outbox.hasPendingOutbox(entityType: 'quote', entityId: 'q1'), isTrue);
    });
  });
}
