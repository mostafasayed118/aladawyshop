import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// T7 gates: tenant isolation per table, demo seed parity, price integrity,
/// sync-link columns, and the company_id checklist question answered in code:
/// every query below filters `company_id` BY CONSTRUCTION (repos take
/// CompanyConfig)  a `pack` row must never surface through any repository.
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

  Future<void> insertPackProduct() => db
      .into(db.products)
      .insert(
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

  group('seed parity (53 real aladawyshop.com rows  JSON-LD 2026-09-29)', () {
    test('53 products, real category distribution, all supplies', () async {
      expect(await products.count(), demoSeedProductCount);
      expect(demoSeedProductCount, 53);
      final all = await products.all();
      expect(all.length, 53);
      expect(all.map((p) => p.companyId).toSet(), {'supplies'});
      expect(all.map((p) => p.category).toSet().length, 6);
      const distribution = {
        'مستلزمات المائدة': 10,
        'أكياس وتغليف': 6,
        'فويل وورق': 5,
        'لواصق': 4,
        'أدوات المطبخ': 15,
        'العناية بالمنزل': 13,
      };
      for (final entry in distribution.entries) {
        expect(
          all.where((p) => p.category == entry.key).length,
          entry.value,
          reason: entry.key,
        );
      }
      // REAL shelf flags: 6 bestSellers, 7 جديد, 19 with a TRUE wholesale
      // tier (gap 1.2–25%, no fixed range)  bestSeller does NOT imply one.
      expect(all.where((p) => p.bestSeller).length, 6);
      expect(all.where((p) => p.isNew).length, 7);
      expect(
        all
            .where(
              (p) =>
                  p.wholesalePrice != null && p.wholesalePrice! < p.retailPrice,
            )
            .length,
        19,
      );
      // UNIQUE(company_id, code) holds across the whole shelf.
      expect(all.map((p) => p.code).toSet().length, 53);
      // Sync-link columns stay null until the first sync.
      expect(
        all.every(
          (p) =>
              p.serverId == null &&
              p.serverUpdatedAt == null &&
              p.deletedAt == null,
        ),
        isTrue,
      );
    });

    test('unit distribution (قطعة/باكو/كيلو/رول/متر/طقم)', () async {
      final all = await products.all();
      const units = {
        'قطعة': 18,
        'باكو': 19,
        'كيلو': 6,
        'رول': 5,
        'متر': 0,
        'طقم': 5,
      };
      for (final entry in units.entries) {
        expect(
          all.where((p) => p.unit == entry.key).length,
          entry.value,
          reason: entry.key,
        );
      }
      expect(
        all.map((p) => p.unit).toSet().length,
        5,
      ); // متر unused on the shelf
    });

    test('D1 columns populated from the real catalog', () async {
      final all = await products.all();
      // Every row carries description + bundled image + provenance link.
      expect(all.every((p) => p.description?.isNotEmpty ?? false), isTrue);
      expect(
        all.every((p) => p.imagePath.startsWith('assets/products/')),
        isTrue,
      );
      expect(
        all.every(
          (p) =>
              p.sourceUrl?.startsWith('https://aladawyshop.com/product/') ??
              false,
        ),
        isTrue,
      );
      // The bundled webp exists on disk for every store code.
      for (final p in all) {
        expect(File(p.imagePath).existsSync(), isTrue, reason: p.imagePath);
      }
      // Order floors from the store list (كوب شاي 59: 20 باكو، بمضاعفات 10).
      final tea = all.firstWhere((p) => p.code == '59');
      expect(tea.minQty, 20);
      expect(tea.qtyMultiple, 10);
    });

    test(
      'code 445 appears once, in العناية بالمنزل (real site category)',
      () async {
        final rows = await (db.select(
          db.products,
        )..where((t) => t.code.equals('445'))).get();
        expect(rows.length, 1);
        expect(rows.single.category, 'العناية بالمنزل');
        expect(rows.single.bestSeller, isTrue);
      },
    );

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
          expect(
            p.wholesalePrice,
            lessThanOrEqualTo(p.retailPrice),
            reason: p.code,
          );
        }
      }
    });
  });

  group('byCodes (SYNC-PERF set-query)', () {
    test('multi-code fetch, tenant-scoped, missing codes absent', () async {
      await insertPackProduct(); // same code '59', other tenant
      final rows = await products.byCodes(['229', '136', '59', 'NOPE']);
      expect(rows.map((p) => p.code).toSet(), {'229', '136', '59'});
      expect(rows.every((p) => p.companyId == 'supplies'), isTrue);
    });

    test('duplicate codes resolve to one row per code', () async {
      final rows = await products.byCodes(['229', '229', '229']);
      expect(rows, hasLength(1));
      expect(rows.single.code, '229');
    });

    test('empty list short-circuits without hitting the db', () async {
      await db.close();
      expect(await products.byCodes(const []), isEmpty);
    });
  });

  group('isolation  pack rows invisible everywhere', () {
    test('products: all/count/byCategory/byCode ignore pack', () async {
      await insertPackProduct();
      expect(await products.count(), demoSeedProductCount);
      expect((await products.all()).any((p) => p.id == 'pack-row'), isFalse);
      expect(await products.byCategory('لواصق'), hasLength(4));
      expect((await products.byCode('59'))?.companyId, 'supplies');
    });

    test(
      '(company, code) unique per tenant, reusable across tenants',
      () async {
        await expectLater(
          db
              .into(db.products)
              .insert(
                ProductsCompanion.insert(
                  id: 'dup',
                  companyId: 'supplies',
                  code: '59',
                  nameAr: 'x',
                  nameEn: 'x',
                  category: 'لواصق',
                  retailPrice: 1,
                  unit: 'قطعة',
                ),
              ),
          throwsA(anything),
        );
        await insertPackProduct(); // same code, other tenant: fine
        expect(await products.byCode('59'), isNotNull);
      },
    );

    test(
      'quotes + items: pack quote invisible, items scoped by quote',
      () async {
        // S-15 G8: cart submit is the only quote writer (createDraft retired).
        final svc = QuoteService(
          quotes: quotes,
          items: items,
          products: products,
          outbox: OutboxService(db: db, company: supplies),
          company: supplies,
        );
        final shelf = await products.all();
        final qid = await svc.submitQuote(
          lines: [
            CartLine(product: shelf.firstWhere((p) => p.code == '59'), qty: 20),
          ],
          wholesale: false,
        );
        await db
            .into(db.quotes)
            .insert(
              QuotesCompanion.insert(
                id: 'pack-q',
                companyId: 'pack',
                createdAt: 0,
              ),
            );
        await db
            .into(db.quoteItems)
            .insert(
              QuoteItemsCompanion.insert(
                id: 'pack-i',
                companyId: 'pack',
                quoteId: 'pack-q',
                productId: 'p1',
                priceSnapshot: 1,
              ),
            );

        expect((await quotes.all()).map((q) => q.id), [qid]);
        expect(await quotes.byId('pack-q'), isNull);
        expect((await items.byQuote(qid)).length, 1);
        expect(await items.byQuote('pack-q'), isEmpty);
      },
    );
  });

  group('sync-link columns (sync-design.md §4/§6)', () {
    test(
      'products/quotes carry nullable server_id/server_updated_at/deleted_at',
      () async {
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

        // S-15 G8: quotes are born via cart submit (status 'sent', both totals).
        // NOTE: '59' was just soft-deleted above to prove the products
        // sync-link  the submit uses survivor '136' (S-15 G4 blocks deleted).
        final svc = QuoteService(
          quotes: quotes,
          items: items,
          products: products,
          outbox: OutboxService(db: db, company: supplies),
          company: supplies,
        );
        final shelf = await products.all();
        final qid = await svc.submitQuote(
          lines: [
            CartLine(product: shelf.firstWhere((p) => p.code == '136'), qty: 3),
          ],
          wholesale: false,
        );
        final q = (await quotes.byId(qid))!;
        expect(q.serverId, isNull);
        expect(q.serverUpdatedAt, isNull);
        expect(q.deletedAt, isNull);
        expect(q.status, 'sent');
      },
    );
  });

  group('union proof  outbox works on the same connection', () {
    test(
      'OutboxService enqueues against AppDatabase via SyncSchemaDb',
      () async {
        final outbox = OutboxService(db: db, company: supplies);
        await outbox.enqueue(
          entityType: 'quote',
          entityId: 'q1',
          operation: SyncOperation.create,
          payloadJson: '{}',
        );
        expect(
          await outbox.hasPendingOutbox(entityType: 'quote', entityId: 'q1'),
          isTrue,
        );
      },
    );
  });

  group('bounded reads (audit 2026-10-17)', () {
    Future<void> insertNamedQuote(
      String id, {
      required int createdAt,
      String? name,
      String companyId = 'supplies',
    }) => db
        .into(db.quotes)
        .insert(
          QuotesCompanion.insert(
            id: id,
            companyId: companyId,
            status: const Value('sent'),
            customerName: Value(name),
            createdAt: createdAt,
          ),
        );

    test('distinctCustomerNames: tenant-scoped, distinct, newest first, '
        'capped at 50', () async {
      for (var i = 1; i <= 55; i++) {
        await insertNamedQuote('n$i', createdAt: i, name: 'N$i');
      }
      // Other tenant must never surface.
      await insertNamedQuote(
        'pack',
        createdAt: 60,
        name: 'PackOnly',
        companyId: 'pack',
      );

      final names = await quotes.distinctCustomerNames();
      expect(names, hasLength(50));
      expect(names.first, 'N55');
      expect(names.last, 'N6');
      expect(names, isNot(contains('PackOnly')));
      expect(names, isNot(contains('N5')));
    });

    test(
      'distinctCustomerNames: trims spaces, drops blank/null names',
      () async {
        await insertNamedQuote('a', createdAt: 1, name: 'Ahmed');
        await insertNamedQuote('b', createdAt: 2, name: '  Ahmed  ');
        await insertNamedQuote('blank', createdAt: 3, name: '   ');
        await insertNamedQuote('null', createdAt: 4);

        expect(await quotes.distinctCustomerNames(), ['Ahmed']);
      },
    );

    test(
      'distinctCustomerNames: same-timestamp ties break on id desc',
      () async {
        await insertNamedQuote('a', createdAt: 1000, name: 'Alpha');
        await insertNamedQuote('b', createdAt: 1000, name: 'Beta');

        final first = await quotes.distinctCustomerNames();
        final second = await quotes.distinctCustomerNames();
        expect(first, ['Beta', 'Alpha']);
        expect(second, first);
      },
    );

    test(
      'distinctCustomerNames: trims spaced duplicates before the 50 cap',
      () async {
        for (var i = 0; i < 10; i++) {
          await insertNamedQuote(
            'd${i}a',
            createdAt: 1000 + i * 2,
            name: 'D$i',
          );
          await insertNamedQuote(
            'd${i}b',
            createdAt: 1001 + i * 2,
            name: '  D$i  ',
          );
        }
        for (var i = 0; i < 35; i++) {
          await insertNamedQuote('g$i', createdAt: 100 + i, name: 'G$i');
        }

        final names = await quotes.distinctCustomerNames();
        expect(names, hasLength(45));
        expect(names.where((n) => n.startsWith('D')), hasLength(10));
        expect(names.last, 'G0');
      },
    );

    test(
      'recentQuoteIds: tenant-scoped, newest first, honours limit',
      () async {
        await insertNamedQuote('q1', createdAt: 1000);
        await insertNamedQuote('q2', createdAt: 2000);
        await insertNamedQuote('q3', createdAt: 3000);
        await insertNamedQuote('pack', createdAt: 4000, companyId: 'pack');

        expect(await quotes.recentQuoteIds(limit: 2), ['q3', 'q2']);
        expect(await quotes.recentQuoteIds(limit: 10), ['q3', 'q2', 'q1']);
      },
    );
  });
}
