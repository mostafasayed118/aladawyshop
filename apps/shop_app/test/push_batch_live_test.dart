import 'dart:convert';
import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';

/// LIVE BATCH push (TASK 31) — the real end-to-end proof that the DEFAULT
/// drain path is now one wire request per chunk. OFF by default:
///
///   flutter test test/push_batch_live_test.dart --dart-define=RUN_LIVE_PUSH=true
///     --dart-define-from-file=.env
///     --dart-define=TEST_USER_EMAIL=...
///     --dart-define=TEST_USER_PASSWORD=...
///
/// Same skeleton as push_live_test.dart (SEC-07 + CORE-HARDEN C2: ALL
/// backend values arrive via --dart-define, never committed —
/// `SupabaseConfig.fromEnvironment` no longer carries defaults). The
/// RUN_LIVE_PUSH gate returns BEFORE any config read, so a plain
/// `flutter test` stays green with zero defines; an absent define fails
/// fast instead of attempting a doomed live call. Scenario: seed THREE
/// quotes offline -> ONE SyncEngine.runPush -> assert exactly ONE POST to
/// the deployed `push_outbox_batch` carrying a 3-row ARRAY -> 3 acks with
/// the client quote ids -> crash-replay: resend the same rows, dedup
/// echoes originals. Prints `CLEANUP_QUOTE_IDS=<json array>` so the
/// operator can purge the probe rows server-side (the worker JWT cannot
/// delete quotes — RLS).
// ignore_for_file: avoid_print — the gated live run reports cleanup ids via stdout.
void main() {
  const live = bool.fromEnvironment('RUN_LIVE_PUSH');
  if (!live) return;

  test(
    'live batch: 3 offline quotes -> ONE batch request -> 3 acks -> dedup replay',
    () async {
      const url = String.fromEnvironment('SUPABASE_URL');
      const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
      expect(
        url.isNotEmpty,
        isTrue,
        reason:
            'pass --dart-define=SUPABASE_URL=... (or --dart-define-from-file=.env)',
      );
      expect(
        anonKey.isNotEmpty,
        isTrue,
        reason: 'pass --dart-define=SUPABASE_ANON_KEY=... (never commit it)',
      );

      final requests = <RequestOptions>[];
      final dio = Dio(
        BaseOptions(
          baseUrl: url,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        ),
      )..options.headers['apikey'] = anonKey;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.next(options);
          },
        ),
      );
      String? bearer;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (bearer != null) {
              options.headers['Authorization'] = 'Bearer $bearer';
            }
            options.headers['X-Company-ID'] = 'supplies';
            handler.next(options);
          },
        ),
      );

      const testEmail = String.fromEnvironment(
        'TEST_USER_EMAIL',
        defaultValue: 'test@adawy.local',
      );
      const testPassword = String.fromEnvironment('TEST_USER_PASSWORD');
      expect(
        testPassword.isNotEmpty,
        isTrue,
        reason: 'pass --dart-define=TEST_USER_PASSWORD=... (never commit it)',
      );
      final session = await SupabaseAuthClient(
        dio: dio,
        supabaseUrl: url,
        anonKey: anonKey,
      ).signInWithPassword(email: testEmail, password: testPassword);
      bearer = session.accessToken;

      final tmp = await Directory.systemTemp.createTemp('adawy_live_batch');
      final db = AppDatabase(
        NativeDatabase(File('${tmp.path}/shop_live_batch.db')),
      );
      addTearDown(() async {
        await db.close();
        await tmp.delete(recursive: true);
      });
      final company = CompanyConfig('supplies');
      await seedSupplies(db, company);

      final products = ProductRepository(db: db, company: company);
      final p229 = await products.byCode('229');
      final p136 = await products.byCode('136');
      final outbox = OutboxService(db: db, company: company);
      final quoteService = QuoteService(
        quotes: QuoteRepository(db: db, company: company),
        items: QuoteItemRepository(db: db, company: company),
        products: products,
        outbox: outbox,
        company: company,
      );

      // THREE offline writes -> three pending outbox rows (floor-compliant).
      final quoteIds = <String>[];
      for (final (qty229, qty136) in [(24, 3), (36, 3), (24, 6)]) {
        quoteIds.add(
          await quoteService.submitQuote(
            lines: [
              CartLine(product: p229!, qty: qty229),
              CartLine(product: p136!, qty: qty136),
            ],
            wholesale: true,
          ),
        );
      }
      final rows = await outbox.nextBatch(SyncEngine.batchSize);
      expect(rows, hasLength(3));

      // ONE trigger -> ONE batch request for all three rows.
      final transport = DioSyncTransport(
        dio: dio,
        endpoint: '/functions/v1/push_outbox_batch',
      );
      final engine = SyncEngine(outbox: outbox, transport: transport);
      expect(await engine.recover(), 0);
      final report = await engine.runPush();

      final batchCalls = requests
          .where((r) => r.uri.path.endsWith('push_outbox_batch'))
          .toList();
      expect(
        batchCalls,
        hasLength(1),
        reason: '3 rows fit one chunk — the DEFAULT path must send ONE request',
      );
      final wire = batchCalls.single.data;
      final body = wire is String ? jsonDecode(wire) as Object : wire as Object;
      expect(body, isA<List<dynamic>>());
      final sentKeys = (body as List<dynamic>)
          .map((e) => (e as Map)['key'])
          .toList();
      expect(sentKeys, hasLength(3));
      expect(
        sentKeys.toSet().difference(rows.map((r) => r.idempotencyKey).toSet()),
        isEmpty,
        reason: 'the array carries the outbox keys',
      );

      expect(report.attempted, 3);
      expect(report.failed, 0);
      expect(
        {for (final a in report.acked) a.serverId},
        quoteIds.toSet(),
        reason: 'quotes.id IS the client quote_id',
      );
      for (final qid in quoteIds) {
        expect(
          await outbox.hasPendingOutbox(entityType: 'quote', entityId: qid),
          isFalse,
        );
      }
      // The replay proof re-sends the exact same rows — keep them around.
      final sentRows = List.of(rows);

      // Crash-replay (cheap): same keys, same payloads — server dedups per row
      // and echoes the ORIGINAL ids/updated_at.
      final replay = await transport.pushBatch(sentRows);
      expect(replay.status, BatchPushStatus.ok);
      final byKey = {for (final r in replay.rows) r.idempotencyKey: r};
      final ackByKey = {
        for (final a in report.acked)
          rows.singleWhere((r) => r.id == a.outboxId).idempotencyKey: a,
      };
      for (final entry in ackByKey.entries) {
        final v = byKey[entry.key]!;
        expect(v.ok, isTrue, reason: 'dedup must ack a resent committed row');
        expect(v.serverId, entry.value.serverId);
        expect(
          v.serverUpdatedAt,
          entry.value.serverUpdatedAt,
          reason: 'dedup echoes the ORIGINAL updated_at',
        );
      }

      print(
        'CLEANUP_QUOTE_IDS=${jsonEncode(report.acked.map((a) => a.serverId).toList())}',
      );
    },
  );
}
