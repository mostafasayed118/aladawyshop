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
import 'package:uuid/uuid.dart';

/// LIVE push against the real Supabase project — OFF by default so the
/// normal suite (`melos run test`) never touches the cloud:
///
///   flutter test test/push_live_test.dart --dart-define=RUN_LIVE_PUSH=true
///     --dart-define-from-file=.env
///     --dart-define=TEST_USER_EMAIL=test@adawy.local
///     --dart-define=TEST_USER_PASSWORD=...
///
/// ALL backend values (URL + anon key + credentials) arrive via
/// `--dart-define` (SEC-07 + CORE-HARDEN C2: `SupabaseConfig.fromEnvironment`
/// no longer carries committed defaults). The RUN_LIVE_PUSH gate returns
/// BEFORE any config read, so a plain `flutter test` stays green with zero
/// defines. An absent define fails fast with a clear message instead of
/// attempting a doomed live call. Runs the REAL app stack headlessly (the
/// GUI route cannot be driven from CI): SupabaseAuthClient (real gotrue
/// sign-in) -> QuoteService (real Drift file DB, seeded catalog) -> SyncEngine
/// + DioSyncTransport -> the deployed `push_outbox_batch` Edge Function. The
/// ONLY shortcut vs the running app is the bearer injection (an inline
/// interceptor instead of SecureStorage->AuthInterceptor — that chain is
/// covered by dio_factory tests). Leaves its quote in the cloud deliberately:
/// it is the evidence of the first real push.
void main() {
  const live = bool.fromEnvironment('RUN_LIVE_PUSH');
  if (!live) return;

  test('first real push: offline quote -> SyncEngine -> cloud', () async {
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

    final dio = Dio(
      BaseOptions(
        baseUrl: url,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
      ),
    )..options.headers['apikey'] = anonKey;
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

    // 1. REAL sign-in (the same client the app's AuthRepository delegates to).
    // SEC-07: no committed credential — operator passes both via dart-define.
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

    // 2. Real file DB (same shape as the app's), seeded with the 53 products.
    final tmp = await Directory.systemTemp.createTemp('adawy_live_push');
    final db = AppDatabase(
      NativeDatabase(File('${tmp.path}/shop_live_push.db')),
    );
    addTearDown(() async {
      await db.close();
      await tmp.delete(recursive: true);
    });
    final company = CompanyConfig('supplies');
    await seedSupplies(db, company);

    // 3. OFFLINE write: quote + items + outbox row in one local transaction.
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
      // B11-8: the update leg mirrors the real app — owner attribution rides.
      resolveUid: () async => session.userId,
    );
    final quoteId = await quoteService.submitQuote(
      lines: [
        CartLine(product: p229!, qty: 24),
        CartLine(product: p136!, qty: 3),
      ],
      wholesale: true,
    );

    // Hold the immutable outbox row BEFORE the push — resending it afterwards
    // simulates a lost ack (same Idempotency-Key, same payload).
    final pending = await outbox.nextBatch(SyncEngine.batchSize);
    expect(pending, hasLength(1));
    final row = pending.single;
    expect(row.idempotencyKey, isNotEmpty);

    // 4. Push through the REAL engine + transport + cloud function.
    final transport = DioSyncTransport(
      dio: dio,
      endpoint: '/functions/v1/push_outbox_batch',
    );
    final engine = SyncEngine(outbox: outbox, transport: transport);
    expect(await engine.recover(), 0);
    final report = await engine.runPush();
    expect(report.attempted, 1, reason: 'one pending row was queued');
    expect(report.failed, 0, reason: 'the cloud accepted the quote');
    expect(
      report.acked.single.serverId,
      quoteId,
      reason: 'quotes.id IS the client quote_id',
    );
    expect(report.acked.single.serverUpdatedAt, greaterThan(0));
    expect(
      await outbox.hasPendingOutbox(entityType: 'quote', entityId: quoteId),
      isFalse,
    );

    // 5. Idempotency proof: resend the SAME row -> 200 + ORIGINAL result.
    final outcome = await transport.push(row);
    expect(outcome, isA<PushSuccess>());
    final resend = outcome as PushSuccess;
    expect(resend.serverId, report.acked.single.serverId);
    expect(
      resend.serverUpdatedAt,
      report.acked.single.serverUpdatedAt,
      reason:
          'the dedup answer must carry the original updated_at — '
          'a different one would mean the updated_at trigger fired '
          'outside the idempotent path',
    );

    // 6. B11-6/B11-8: the update_quote leg — quote-level edit (customer +
    //    delivery) rides the engine through the v2 batch dispatcher
    //    (payload->>'type' = 'update_quote' -> public.push_update_quote).
    await quoteService.updateQuote(
      quoteId: quoteId,
      customerName: 'محمود ليف',
      customerPhone: '01000000000',
      deliveryAddress: 'مصر الجديدة، القاهرة',
      deliverySlot: 'بكرة الصبح',
    );
    final updBatch = await outbox.nextBatch(SyncEngine.batchSize);
    expect(updBatch, hasLength(1));
    expect(updBatch.single.operation, SyncOperation.update);
    final updReport = await engine.runPush();
    expect(updReport.attempted, 1, reason: 'the update row was queued');
    expect(updReport.failed, 0, reason: 'the cloud accepted the update');

    // 7. Server-side truth via the member read (quotes_read): the row now
    //    carries the edited texts verbatim, status still 'sent'.
    final verify = await dio.get(
      '/rest/v1/quotes',
      queryParameters: {
        'id': 'eq.$quoteId',
        'select':
            'customer_name,customer_phone,delivery_address,delivery_slot,status',
      },
    );
    expect(verify.data, hasLength(1));
    final qRow = (verify.data as List).single as Map<String, dynamic>;
    expect(qRow['customer_name'], 'محمود ليف');
    expect(qRow['customer_phone'], '01000000000');
    expect(qRow['delivery_address'], 'مصر الجديدة، القاهرة');
    expect(qRow['delivery_slot'], 'بكرة الصبح');
    expect(qRow['status'], 'sent');

    // 8. The backstop: an update against a NONEXISTENT quote answers the
    //    FINAL `quote_not_editable` verdict — through the REAL batch path
    //    (the engine's route), classified FINAL by the client mirror regex.
    final doomedId = const Uuid().v4();
    await quoteService.updateQuote(quoteId: doomedId, customerName: 'x');
    final doomedBatch = await outbox.nextBatch(SyncEngine.batchSize);
    expect(doomedBatch, hasLength(1));
    final doomedOutcome = await transport.pushBatch(doomedBatch);
    expect(doomedOutcome.status, BatchPushStatus.ok);
    final doomedVerdict = doomedOutcome.rows.single;
    expect(doomedVerdict.ok, isFalse);
    expect(doomedVerdict.error, 'quote_not_editable');
    expect(
      doomedVerdict.retryable,
      isFalse,
      reason: 'quote_not_editable is FINAL',
    );
  });
}
