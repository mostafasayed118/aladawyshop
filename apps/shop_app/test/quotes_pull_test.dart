import 'dart:convert';
import 'dart:typed_data';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/repositories/quote_pull_applier.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/sync/services/quotes_pull_transport.dart';

/// TASK QUOTES-PULL gates, executed — not trusted:
/// 1. since-window paging (offset always 0 — T11 §10): every fetch re-queries
///    the window head, pages advance only through the committed cursor.
/// 2. tie-cursor no-drop: rows sharing one `updated_at` all arrive.
/// 3. unacked-skip: a row this device still owns is never overwritten.
/// 4. wire contract: the PostgREST transport builds the composite window and
///    emits the canonical cursor keys the engine reads.
///
/// Fakes model the DOCUMENTED server (honor `since`/`sinceId`, ascending,
/// `limit`-sized pages). Offset-keyed scripts are forbidden (AGENTS.md) —
/// they model a non-contractual server and prove nothing.
void main() {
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

  /// Server quote row as the transport emits it (canonical cursor keys +
  /// raw columns + embedded items — see [DioQuotesPullTransport]).
  Map<String, dynamic> serverQuote(
    String id, {
    required int ts,
    double retail = 10,
    double wholesale = 8,
    List<Map<String, dynamic>> items = const [],
  }) => {
    'server_id': id,
    'server_updated_at': ts,
    'id': id,
    'status': 'sent',
    'total_retail': retail,
    'total_wholesale': wholesale,
    'created_at': ts - 50,
    'quote_items': items,
  };

  /// Since-honoring fake: composite `(updated_at, id)` window, ascending
  /// order, `limit`-sized pages — the documented server contract.
  _ServerFake fakeFor(List<Map<String, dynamic>> records) =>
      _ServerFake(records);

  group('engine — quotes scope paging', () {
    test(
      'since-window paging: pages advance through distinct timestamps',
      () async {
        final records = [
          serverQuote('qa', ts: 100),
          serverQuote('qb', ts: 200),
          serverQuote('qc', ts: 300),
        ];
        final transport = fakeFor(records);
        final engine = PullEngine(outbox: outbox, transport: transport);

        final report = await engine.pullScope(
          scope: 'quotes',
          apply: (page) => applyQuoteRecords(db, supplies, outbox, page),
          pageSize: 2,
        );

        // offset 0 forever: each call re-queries the window head, and the
        // `since` sequence follows the committed cursor, never an index.
        expect(transport.sinces, [0, 200, 300]);
        expect(transport.sinceIds, ['', 'qb', 'qc']);
        expect(report.pagesFetched, 3); // 2 + 1 + empty
        expect(report.recordsApplied, 3);
        expect(report.cursor, 300);
        final quotes = await QuoteRepository(db: db, company: supplies).all();
        expect(quotes.map((q) => q.id), containsAll(['qa', 'qb', 'qc']));
      },
    );

    test('tie-cursor no-drop: rows sharing one timestamp all arrive', () async {
      // Bulk-update shape: five rows stamped with the SAME updated_at —
      // a scalar cursor would drop every tied row after the first page.
      final records = [
        for (var i = 0; i < 5; i++) serverQuote('tie-$i', ts: 424242),
      ];
      final transport = fakeFor(records);
      final engine = PullEngine(outbox: outbox, transport: transport);

      final report = await engine.pullScope(
        scope: 'quotes',
        apply: (page) => applyQuoteRecords(db, supplies, outbox, page),
        pageSize: 2,
      );

      expect(report.pagesFetched, 4); // 2+2+1+empty
      expect(report.recordsApplied, 5);
      expect(report.cursor, 424242);
      expect(
        await QuoteRepository(
          db: db,
          company: supplies,
        ).all().then((r) => r.length),
        5,
      );
    });

    test(
      'tombstoned unknown rows insert nothing; known rows soft-delete',
      () async {
        await db
            .into(db.quotes)
            .insert(
              QuotesCompanion.insert(
                id: 'srv-known',
                companyId: supplies.companyId,
                createdAt: 0,
              ),
            );
        final transport = fakeFor([
          serverQuote('srv-ghost', ts: 100)
            ..['deleted_at'] = 123, // deleted server-side, never seen locally
          serverQuote('srv-known', ts: 200)..['deleted_at'] = 456,
        ]);
        final engine = PullEngine(outbox: outbox, transport: transport);

        final report = await engine.pullScope(
          scope: 'quotes',
          apply: (page) => applyQuoteRecords(db, supplies, outbox, page),
        );

        expect(report.recordsApplied, 2);
        final repo = QuoteRepository(db: db, company: supplies);
        expect(await repo.byId('srv-ghost'), isNull);
        expect((await repo.byId('srv-known'))!.deletedAt, 456);
      },
    );
  });

  group('applier — upsert by server_id, skip unacked', () {
    test('skips a row the device still owns, applies it once acked', () async {
      // This device pushed Q1: local row exists, outbox row is NOT acked.
      await db
          .into(db.quotes)
          .insert(
            QuotesCompanion.insert(
              id: 'Q1',
              companyId: supplies.companyId,
              status: const Value('sent'),
              totalRetail: const Value(1),
              totalWholesale: const Value(1),
              createdAt: 0,
            ),
          );
      final outboxRow = await outbox.enqueue(
        entityType: 'quote',
        entityId: 'Q1',
        operation: SyncOperation.create,
        payloadJson: '{}',
      );

      await applyQuoteRecords(db, supplies, outbox, [
        serverQuote('Q1', ts: 500, retail: 99, wholesale: 88),
      ]);

      var q = (await QuoteRepository(db: db, company: supplies).byId('Q1'))!;
      expect(q.totalRetail, 1.0); // untouched — local is newer until acked
      expect(q.totalWholesale, 1.0);
      expect(q.serverUpdatedAt, isNull);

      await outbox.markAcked(outboxRow.id);
      await applyQuoteRecords(db, supplies, outbox, [
        serverQuote('Q1', ts: 500, retail: 99, wholesale: 88),
      ]);

      q = (await QuoteRepository(db: db, company: supplies).byId('Q1'))!;
      expect(q.totalRetail, 99.0);
      expect(q.totalWholesale, 88.0);
      expect(q.serverId, 'Q1'); // hard link backfilled
      expect(q.serverUpdatedAt, 500);
    });

    test(
      'a new server quote lands in quotes + quote_items with mapped products',
      () async {
        // Shelf link: seed row '229' upgrades to its server product id.
        await (db.update(db.products)..where((t) => t.code.equals('229')))
            .write(const ProductsCompanion(serverId: Value('prod-srv-229')));

        final record = serverQuote(
          'srv-new',
          ts: 500,
          retail: 116,
          wholesale: 94,
          items: [
            {
              'id': 'srv-i1',
              'product_id': 'prod-srv-229',
              'qty': 2,
              'price_snapshot': 38.0,
            },
            {
              'id': 'srv-i2',
              'product_id': 'prod-ghost',
              'qty': 1,
              'price_snapshot': 40.0,
            },
          ],
        );
        await applyQuoteRecords(db, supplies, outbox, [record]);
        // Replay (cursor crash + resume): idempotent, no item dupes.
        await applyQuoteRecords(db, supplies, outbox, [record]);

        final repo = QuoteRepository(db: db, company: supplies);
        final q = (await repo.byId('srv-new'))!;
        expect(q.companyId, 'supplies');
        expect(q.status, 'sent');
        expect(q.totalRetail, 116.0);
        expect(q.totalWholesale, 94.0);
        expect(q.createdAt, 450); // server created_at, not local now()
        expect(q.serverId, 'srv-new');
        expect(q.serverUpdatedAt, 500);

        final stored = await QuoteItemRepository(
          db: db,
          company: supplies,
        ).byQuote('srv-new');
        expect(stored.length, 2); // replay did not duplicate
        final local229 = (await ProductRepository(
          db: db,
          company: supplies,
        ).byCode('229'))!;
        expect(
          stored.firstWhere((i) => i.id == 'srv-i1').productId,
          local229.id, // server product id resolved to the local shelf row
        );
        expect(
          stored.firstWhere((i) => i.id == 'srv-i2').productId,
          'prod-ghost', // unknown product keeps the server id verbatim
        );
      },
    );

    test('tenant isolation: lookups and writes stay company-scoped', () async {
      // A pack-owned local row (fictional on this single-tenant device, but
      // proves the scoping) plus each company pulling its own scope.
      await db
          .into(db.quotes)
          .insert(
            QuotesCompanion.insert(
              id: 'srv-x',
              companyId: 'pack',
              totalRetail: const Value(7),
              totalWholesale: const Value(7),
              createdAt: 0,
            ),
          );
      final pack = CompanyConfig('pack');
      final packOutbox = OutboxService(db: db, company: pack);

      // Supplies pull of ITS server row: writes a supplies-owned row only.
      await applyQuoteRecords(db, supplies, outbox, [
        serverQuote('srv-supplies-1', ts: 900, retail: 1, wholesale: 1),
      ]);
      // Pack pull of ITS server row: resolves the pack twin by the
      // pack-scoped lookup, never by a global id scan.
      await applyQuoteRecords(db, pack, packOutbox, [
        serverQuote('srv-x', ts: 900, retail: 3, wholesale: 3),
      ]);

      // The pack row was merged only by the pack-scoped apply…
      final packQuote = await QuoteRepository(
        db: db,
        company: pack,
      ).byId('srv-x');
      expect(packQuote!.totalRetail, 3.0);
      expect(packQuote.serverUpdatedAt, 900);
      // …and every supplies-pulled row carries the supplies tenant stamp.
      final suppliesRows = await QuoteRepository(
        db: db,
        company: supplies,
      ).all();
      expect(suppliesRows.map((q) => q.companyId), everyElement('supplies'));
      expect(suppliesRows.map((q) => q.id), contains('srv-supplies-1'));
      expect(suppliesRows.map((q) => q.id), isNot(contains('srv-x')));
    });
  });

  group('transport — PostgREST wire contract', () {
    test(
      'page 2 builds the composite window + maps canonical cursor keys',
      () async {
        final adapter = _FakeRestAdapter([
          {
            'id': 'srv-1',
            'updated_at': 1234567890123,
            'status': 'sent',
            'total_retail': 10,
            'total_wholesale': 8,
            'created_at': 1,
            'quote_items': [
              {'id': 'i1', 'product_id': 'p1', 'qty': 2, 'price_snapshot': 5},
            ],
          },
        ]);
        final dio = Dio(BaseOptions(baseUrl: 'https://x.test'))
          ..httpClientAdapter = adapter;
        final transport = DioQuotesPullTransport(
          dio: dio,
          endpoint: '/rest/v1/quotes',
          companyId: 'supplies',
        );

        final page = await transport.fetchPage(
          scope: 'quotes',
          since: 100,
          limit: 7,
          offset: 0,
          sinceId: 'abc-uuid',
        );

        expect(
          adapter.query!['or'],
          '(updated_at.gt.100,and(updated_at.eq.100,id.gt.abc-uuid))',
        );
        expect(adapter.query!.containsKey('updated_at'), isFalse);
        expect(adapter.query!['order'], 'updated_at.asc,id.asc');
        expect(adapter.query!['company_id'], 'eq.supplies');
        expect(adapter.query!['limit'], 7);
        expect(adapter.query!['select'], contains('quote_items'));

        final r = page.records.single;
        expect(r['server_id'], 'srv-1'); // engine cursor keys
        expect(r['server_updated_at'], 1234567890123);
        expect(r['status'], 'sent'); // raw columns ride along for the applier
        expect((r['quote_items'] as List).length, 1);
      },
    );

    test('page 1 (no tie-breaker yet) uses the bare gt window', () async {
      final adapter = _FakeRestAdapter(const []);
      final dio = Dio(BaseOptions(baseUrl: 'https://x.test'))
        ..httpClientAdapter = adapter;
      final transport = DioQuotesPullTransport(
        dio: dio,
        endpoint: '/rest/v1/quotes',
        companyId: 'supplies',
      );

      final page = await transport.fetchPage(
        scope: 'quotes',
        since: 0,
        limit: 100,
        offset: 0,
      );

      expect(page.records, isEmpty);
      expect(adapter.query!['updated_at'], 'gt.0'); // `id.gt.""` = invalid uuid
      expect(adapter.query!.containsKey('or'), isFalse);
    });

    test(
      'SHOP-PERF P2: large raw-JSON page decodes off the UI isolate — '
      'identical records, identical apply results',
      () async {
        // text/plain keeps Dio from pre-decoding: the body reaches the
        // transport as a String, so the compute() seam (_tryDecode) is the
        // code under test. 300 quotes x 3 items — well past one UI-frame
        // decode budget, small enough for CI.
        final payload = <Map<String, dynamic>>[
          for (var i = 0; i < 300; i++)
            {
              'id': 'srv-big-$i',
              'updated_at': 1700000000000 + i,
              'status': 'sent',
              'total_retail': 10.0 + i,
              'total_wholesale': 8.0 + i,
              'created_at': 1700000000000 + i - 50,
              'quote_items': [
                for (var j = 0; j < 3; j++)
                  {
                    'id': 'srv-big-$i-i$j',
                    'product_id': 'p$j',
                    'qty': j + 1,
                    'price_snapshot': 5.0 + j,
                  },
              ],
            },
        ];
        final adapter = _FakeRestAdapter(payload, contentType: 'text/plain');
        final dio = Dio(BaseOptions(baseUrl: 'https://x.test'))
          ..httpClientAdapter = adapter;
        final transport = DioQuotesPullTransport(
          dio: dio,
          endpoint: '/rest/v1/quotes',
          companyId: 'supplies',
        );

        final page = await transport.fetchPage(
          scope: 'quotes',
          since: 0,
          limit: 1000,
          offset: 0,
        );

        // The isolate hop is invisible to the caller — the decoded records
        // match what a main-isolate jsonDecode would have yielded, with the
        // same canonical cursor keys (applied on the main isolate after the
        // boundary; nothing but maps/lists/nums/strings ever crossed).
        expect(page.records, hasLength(300));
        expect(
          page.records.every((r) => r['server_id'] == r['id']),
          isTrue,
        );
        expect(
          page.records.every(
            (r) => r['server_updated_at'] == r['updated_at'],
          ),
          isTrue,
        );

        // Identical APPLY results: the decoded maps drive the real applier.
        await applyQuoteRecords(db, supplies, outbox, page.records);
        final repo = QuoteRepository(db: db, company: supplies);
        expect(await repo.all().then((r) => r.length), 300);
        final mid = (await repo.byId('srv-big-150'))!;
        expect(mid.totalRetail, 160.0);
        expect(mid.serverUpdatedAt, 1700000000150);
        final items = await QuoteItemRepository(
          db: db,
          company: supplies,
        ).byQuotes(['srv-big-150']);
        expect(items, hasLength(3));
      },
    );

    test('HTTP error → PullException; non-list body → PullException', () async {
      final dio403 = Dio(BaseOptions(baseUrl: 'https://x.test'))
        ..httpClientAdapter = _FakeRestAdapter({
          'message': 'forbidden',
        }, status: 403);
      final t403 = DioQuotesPullTransport(
        dio: dio403,
        endpoint: '/rest/v1/quotes',
        companyId: 'supplies',
      );
      await expectLater(
        t403.fetchPage(scope: 'quotes', since: 0, limit: 10, offset: 0),
        throwsA(
          isA<PullException>().having((e) => e.message, 'message', 'HTTP 403'),
        ),
      );

      final dioBad = Dio(BaseOptions(baseUrl: 'https://x.test'))
        ..httpClientAdapter = _FakeRestAdapter({'unexpected': 'object'});
      final tBad = DioQuotesPullTransport(
        dio: dioBad,
        endpoint: '/rest/v1/quotes',
        companyId: 'supplies',
      );
      await expectLater(
        tBad.fetchPage(scope: 'quotes', since: 0, limit: 10, offset: 0),
        throwsA(
          isA<PullException>().having(
            (e) => e.message,
            'message',
            'expected a JSON list page',
          ),
        ),
      );
    });
  });
}

/// Models the documented quotes endpoint: composite window filter, ascending
/// order, `limit` page size. NO offset keying (AGENTS.md) — the engine always
/// fetches the window head.
class _ServerFake extends PullTransport {
  _ServerFake(this.records);

  final List<Map<String, dynamic>> records;
  int calls = 0;
  final List<int> sinces = [];
  final List<String> sinceIds = [];

  @override
  Future<PullPage> fetchPage({
    required String scope,
    required int since,
    required int limit,
    required int offset,
    String sinceId = '',
  }) async {
    calls++;
    sinces.add(since);
    sinceIds.add(sinceId);
    final fresh =
        records.where((r) {
          final ts = (r['server_updated_at'] as num).toInt();
          if (ts != since) return ts > since;
          final id = (r['server_id'] ?? '') as String;
          return id.compareTo(sinceId) > 0;
        }).toList()..sort((a, b) {
          final ta = (a['server_updated_at'] as num).toInt();
          final tb = (b['server_updated_at'] as num).toInt();
          if (ta != tb) return ta.compareTo(tb);
          return (a['server_id'] as String).compareTo(b['server_id'] as String);
        });
    return PullPage(fresh.take(limit).toList());
  }
}

/// In-memory Dio adapter — the suite makes ZERO live calls.
class _FakeRestAdapter implements HttpClientAdapter {
  _FakeRestAdapter(this.body, {this.status = 200, String? contentType})
    : contentType = contentType ?? Headers.jsonContentType;

  final Object? body;
  final int status;

  /// SHOP-PERF P2: a non-JSON content type leaves `res.data` a raw String —
  /// the transport's own decode seam runs instead of Dio's transformer.
  final String contentType;
  int calls = 0;
  Map<String, dynamic>? query;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    query = options.queryParameters;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }
}
