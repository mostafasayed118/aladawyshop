import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/product_pull_mapper.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'fakes.dart';

/// sync-design.md §10 checklist, executed — not trusted:
/// 1. offline write → app close → online open → all `acked`, no dupes,
///    same idempotency keys (server dedupes resends).
/// 2. crash mid-push (`syncing` orphans) → reopen → `pending` → `acked`.
/// 3. pull killed mid-pages resumes from the committed cursor, no loss/dupes.
/// 4. tenant isolation: company B sees/writes nothing of company A.
///
/// Restart tests use a FILE database (memory dies with the connection —
/// that would prove nothing about close/reopen).
void main() {
  group('§10 restart — file DB in systemTemp', () {
    late Directory tmp;
    late String path;
    late CompanyConfig supplies;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('adawy_sync10_');
      path = '${tmp.path}${Platform.pathSeparator}shop.db';
      supplies = CompanyConfig('supplies');
    });

    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    Future<AppDatabase> open() async {
      final db = AppDatabase(NativeDatabase(File(path)));
      await seedSupplies(db, supplies);
      return db;
    }

    QuoteService serviceFor(AppDatabase db) => QuoteService(
      quotes: QuoteRepository(db: db, company: supplies),
      items: QuoteItemRepository(db: db, company: supplies),
      products: ProductRepository(db: db, company: supplies),
      outbox: OutboxService(db: db, company: supplies),
      company: supplies,
    );

    Future<List<CartLine>> lines(AppDatabase db) async {
      final all = await ProductRepository(db: db, company: supplies).all();
      return [
        CartLine(product: all.firstWhere((p) => p.code == '229'), qty: 24),
        CartLine(product: all.firstWhere((p) => p.code == '136'), qty: 3),
      ];
    }

    Future<List<SyncOutboxData>> outboxRows(AppDatabase db) => (db.select(
      db.syncOutbox,
    )..where((t) => t.companyId.equals('supplies'))).get();

    test(
      'offline x2 → close → online: both acked once, keys unchanged',
      () async {
        // OFFLINE: two local submits, no push.
        var db = await open();
        final cart = await lines(db);
        await serviceFor(db).submitQuote(lines: cart, wholesale: false);
        await serviceFor(db).submitQuote(lines: cart, wholesale: true);
        final keysBefore = (await outboxRows(
          db,
        )).map((r) => r.idempotencyKey).toSet();
        expect(keysBefore.length, 2);
        await db.close();

        // CLOSE → OPEN ONLINE: fresh engine over the same file.
        db = await open();
        final outbox = OutboxService(db: db, company: supplies);
        final seenKeys = <String>[];
        final push = FakePushTransport()
          ..onPush = (row) {
            seenKeys.add(row.idempotencyKey);
            return PushSuccess(serverId: 'srv-${row.id}', serverUpdatedAt: 7);
          };
        final engine = SyncEngine(outbox: outbox, transport: push);

        expect(await engine.recover(), 0); // nothing was in-flight
        final report = await engine.runPush();
        expect(report.attempted, 2);
        expect(report.acked.length, 2);
        expect(report.failed, 0);
        expect(push.calls, 2);
        // Same keys the offline writes generated — the server dedupes on these.
        expect(seenKeys.toSet(), keysBefore);
        expect(await outbox.pendingCount(), 0);

        // Second trigger pushes NOTHING — acked rows are never re-sent.
        final again = await engine.runPush();
        expect(again.attempted, 0);
        expect(push.calls, 2);
        await db.close();
      },
    );

    test(
      'crash mid-push: syncing orphan → pending → acked, same key',
      () async {
        var db = await open();
        await serviceFor(
          db,
        ).submitQuote(lines: await lines(db), wholesale: false);
        final rows = await outboxRows(db);
        expect(rows.length, 1);
        final key = rows.single.idempotencyKey;
        // KILL right after markSyncing, before any ack (the crash window).
        await OutboxService(
          db: db,
          company: supplies,
        ).markSyncing([rows.single.id]);
        await db.close();

        db = await open();
        final outbox = OutboxService(db: db, company: supplies);
        final seenKeys = <String>[];
        final push = FakePushTransport()
          ..onPush = (row) {
            seenKeys.add(row.idempotencyKey);
            return PushSuccess(serverId: 'srv-${row.id}', serverUpdatedAt: 7);
          };
        final engine = SyncEngine(outbox: outbox, transport: push);

        expect(await engine.recover(), 1);
        final report = await engine.runPush();
        expect(report.acked.length, 1);
        expect(push.calls, 1);
        expect(seenKeys.single, key); // key survived the crash, never rewritten
        expect(await outbox.pendingCount(), 0);
        await db.close();
      },
    );
  });

  group('§10 pull resume — memory DB', () {
    late AppDatabase db;
    late CompanyConfig supplies;
    late OutboxService outbox;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      supplies = CompanyConfig('supplies');
      await seedSupplies(db, supplies);
      outbox = OutboxService(db: db, company: supplies);
    });

    tearDown(() async => db.close());

    // Server records (code-matched: seed rows have no server_id yet —
    // the first-pull-after-seed path), ascending timestamps.
    List<Map<String, dynamic>> records(List<String> codes, int baseTs) => [
      for (var i = 0; i < codes.length; i++)
        {
          'code': codes[i],
          'name_ar': 'محدّث ${codes[i]}',
          'retail_price': 1000.0 + i,
          'server_updated_at': baseTs + i * 100,
        },
    ];

    test(
      'killed on page 2 resumes from cursor: 5 applied once, cursor=max',
      () async {
        const codes = ['59', '136', '363', '229', '198'];
        final transport = _PagedPullTransport(
          records(codes, 100),
          failOnSecondFetchOnce: true,
        );
        final pull = PullEngine(outbox: outbox, transport: transport);
        Future<void> apply(List<Map<String, dynamic>> r) =>
            applyProductRecords(db, supplies, r);

        // First run dies on page 2 — page 1 (2 records) is already committed.
        await expectLater(
          pull.pullScope(scope: 'products', apply: apply, pageSize: 2),
          throwsA(isA<PullException>()),
        );
        expect(await outbox.getLastPull('products'), 200);

        // Second run resumes from the cursor: 3 remaining, then empty page.
        final report = await pull.pullScope(
          scope: 'products',
          apply: apply,
          pageSize: 2,
        );
        expect(report.recordsApplied, 3);
        expect(report.cursor, 500);
        expect(await outbox.getLastPull('products'), 500);

        // No loss, no dupes: 5 codes updated exactly, catalog still demoSeedProductCount rows.
        final all = await ProductRepository(db: db, company: supplies).all();
        expect(all.length, demoSeedProductCount);
        for (var i = 0; i < codes.length; i++) {
          final p = all.firstWhere((e) => e.code == codes[i]);
          expect(p.retailPrice, 1000.0 + i);
          expect(p.nameAr, 'محدّث ${codes[i]}');
        }
      },
    );
  });

  group('§10 isolation — memory DB', () {
    late AppDatabase db;
    late CompanyConfig supplies;
    late CompanyConfig pack;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      supplies = CompanyConfig('supplies');
      pack = CompanyConfig('pack');
      await seedSupplies(db, supplies);
    });

    tearDown(() async => db.close());

    Future<void> insertPackProduct() => db
        .into(db.products)
        .insert(
          ProductsCompanion.insert(
            id: 'pack-row-1',
            companyId: 'pack',
            code: 'X-1',
            nameAr: 'صنف شركة أخرى',
            nameEn: 'Other tenant item',
            category: 'لواصق',
            retailPrice: 999,
            unit: 'قطعة',
          ),
        );

    test('B sees nothing of A and cannot submit A stock', () async {
      await insertPackProduct();
      final suppliesProducts = ProductRepository(db: db, company: supplies);
      final packProducts = ProductRepository(db: db, company: pack);

      expect((await suppliesProducts.all()).length, demoSeedProductCount);
      expect(await suppliesProducts.byCode('X-1'), isNull);
      expect((await packProducts.byCode('X-1'))?.nameEn, 'Other tenant item');

      // Write path: a cross-tenant product is "unknown" to supplies —
      // the vanish guard throws BEFORE any write (zero side effects).
      final foreign = (await (db.select(
        db.products,
      )..where((t) => t.code.equals('X-1'))).getSingle());
      final service = QuoteService(
        quotes: QuoteRepository(db: db, company: supplies),
        items: QuoteItemRepository(db: db, company: supplies),
        products: suppliesProducts,
        outbox: OutboxService(db: db, company: supplies),
        company: supplies,
      );
      await expectLater(
        service.submitQuote(
          lines: [CartLine(product: foreign, qty: 1)],
          wholesale: false,
        ),
        throwsA(isA<QuoteVanishedException>()),
      );
      expect(await QuoteRepository(db: db, company: supplies).all(), isEmpty);
      expect(await OutboxService(db: db, company: supplies).pendingCount(), 0);
    });

    test('quote + outbox rows are invisible cross-tenant', () async {
      final products = ProductRepository(db: db, company: supplies);
      final all = await products.all();
      final service = QuoteService(
        quotes: QuoteRepository(db: db, company: supplies),
        items: QuoteItemRepository(db: db, company: supplies),
        products: products,
        outbox: OutboxService(db: db, company: supplies),
        company: supplies,
      );
      final id = await service.submitQuote(
        lines: [
          CartLine(product: all.firstWhere((p) => p.code == '229'), qty: 24),
        ],
        wholesale: false,
      );

      expect(
        (await QuoteRepository(db: db, company: supplies).all()).length,
        1,
      );
      expect(await QuoteRepository(db: db, company: pack).byId(id), isNull);
      expect(await QuoteRepository(db: db, company: pack).all(), isEmpty);
      expect(await OutboxService(db: db, company: supplies).pendingCount(), 1);
      expect(await OutboxService(db: db, company: pack).pendingCount(), 0);
    });
  });
}

/// Paged fake with real since/limit semantics + one kill switch: the second
/// fetch throws (death mid-pull); later calls behave — the engine must resume
/// from the committed cursor.
class _PagedPullTransport extends PullTransport {
  final List<Map<String, dynamic>> records;
  bool failOnSecondFetchOnce;
  int calls = 0;
  _PagedPullTransport(this.records, {this.failOnSecondFetchOnce = false});

  @override
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
    String sinceId = '',
  }) async {
    calls++;
    if (failOnSecondFetchOnce && calls > 1) {
      failOnSecondFetchOnce = false;
      throw const PullException('kill mid-pull');
    }
    // Composite cursor, same rule as the server RPC:
    // `(updated_at, id) > (since, sinceId)`.
    final fresh = records.where((r) {
      final ts = (r['server_updated_at'] as num).toInt();
      if (ts != since) return ts > since;
      final id = (r['server_id'] ?? '') as String;
      return id.compareTo(sinceId) > 0;
    }).toList();
    return PullPage(fresh.take(limit).toList());
  }
}
