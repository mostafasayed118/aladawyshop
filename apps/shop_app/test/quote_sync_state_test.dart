import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/features/quote/presentation/widgets/quote_receipt_models.dart';

/// Q-FIX-11 (shop bug-hunt QUOTE wave): the sync-state resolvers' additive
/// gate  the batch resolver must fold rows NEWEST-first (the single
/// variant's contract, mirrored) and both resolvers must read the
/// serverId hint for outbox-row-less quotes (Q-FIX-10, PM design ruling:
/// pull-origin / acked-then-cleaned rows read synced; serverless drafts
/// stay queued). Locally-submitted quotes keep their outbox rows and
/// resolve exactly as the frozen receipt suite pins them.
void main() {
  late AppDatabase db;
  final supplies = CompanyConfig('supplies');

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, supplies);
  });

  tearDown(() => db.close());

  Future<void> localQuote(
    String id, {
    String? serverId,
    String status = 'sent',
    int createdAt = 100,
  }) => db
      .into(db.quotes)
      .insert(
        QuotesCompanion.insert(
          id: id,
          companyId: supplies.companyId,
          status: Value(status),
          createdAt: createdAt,
          serverId: Value(serverId),
        ),
      );

  Future<void> outboxRow(
    String rowId,
    String entityId,
    OutboxStatus status,
    int createdAt,
  ) => db
      .into(db.syncOutbox)
      .insert(
        SyncOutboxCompanion.insert(
          id: rowId,
          companyId: supplies.companyId,
          entityType: 'quote',
          entityId: entityId,
          operation: SyncOperation.create,
          payloadJson: '{}',
          idempotencyKey: 'idem-$rowId',
          status: status,
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

  group('Q-FIX-9: batch resolver folds rows newest-first', () {
    test(
      'create acked + later update failed  the badge reads failed',
      () async {
        await localQuote('q-mix');
        await outboxRow('r1', 'q-mix', OutboxStatus.acked, 1000);
        await outboxRow('r2', 'q-mix', OutboxStatus.failed, 2000);

        final states = await resolveQuoteSyncStates(db, supplies, ['q-mix']);

        expect(states['q-mix'], QuoteSyncState.failed);
      },
    );

    test('insertion order is irrelevant  newest createdAt wins', () async {
      await localQuote('q-mix');
      await outboxRow('r1', 'q-mix', OutboxStatus.failed, 2000);
      await outboxRow('r2', 'q-mix', OutboxStatus.acked, 1000);

      final states = await resolveQuoteSyncStates(db, supplies, ['q-mix']);

      expect(states['q-mix'], QuoteSyncState.failed);
    });

    test('the single variant agrees (newest row wins)', () async {
      await localQuote('q-mix');
      await outboxRow('r1', 'q-mix', OutboxStatus.acked, 1000);
      await outboxRow('r2', 'q-mix', OutboxStatus.failed, 2000);

      expect(
        await resolveQuoteSyncState(db, supplies, 'q-mix'),
        QuoteSyncState.failed,
      );
    });
  });

  group('Q-FIX-10: serverId hint for outbox-row-less quotes', () {
    test('pulled sent row (serverId, no outbox) reads synced', () async {
      await localQuote('srv-pull', serverId: 'srv-1');

      final states = await resolveQuoteSyncStates(db, supplies, ['srv-pull']);
      expect(states['srv-pull'], QuoteSyncState.synced);
      expect(
        await resolveQuoteSyncState(db, supplies, 'srv-pull'),
        QuoteSyncState.synced,
      );
    });

    test('draft (no serverId, no outbox row) reads queued', () async {
      await localQuote('q-draft', status: 'draft');

      final states = await resolveQuoteSyncStates(db, supplies, ['q-draft']);
      expect(states['q-draft'], QuoteSyncState.queued);
      expect(
        await resolveQuoteSyncState(db, supplies, 'q-draft'),
        QuoteSyncState.queued,
      );
    });

    test(
      'a locally-submitted quote keeps its outbox truth (unaffected)',
      () async {
        await localQuote('q-loc');
        await outboxRow('r1', 'q-loc', OutboxStatus.pending, 3000);

        final states = await resolveQuoteSyncStates(db, supplies, ['q-loc']);
        expect(states['q-loc'], QuoteSyncState.queued);
      },
    );

    test('an outbox row outranks the serverId hint (local is newer)', () async {
      await localQuote('q-mixed', serverId: 'srv-2');
      await outboxRow('r1', 'q-mixed', OutboxStatus.failed, 3000);

      final states = await resolveQuoteSyncStates(db, supplies, ['q-mixed']);
      expect(states['q-mixed'], QuoteSyncState.failed);
      expect(
        await resolveQuoteSyncState(db, supplies, 'q-mixed'),
        QuoteSyncState.failed,
      );
    });

    test(
      'mixed page: the ONE extra query resolves only the row-less ids',
      () async {
        await localQuote('srv-a', serverId: 'srv-a');
        await localQuote('q-draft', status: 'draft');
        await localQuote('q-loc');
        await outboxRow('r1', 'q-loc', OutboxStatus.acked, 3000);

        final states = await resolveQuoteSyncStates(db, supplies, [
          'srv-a',
          'q-draft',
          'q-loc',
        ]);
        expect(states['srv-a'], QuoteSyncState.synced);
        expect(states['q-draft'], QuoteSyncState.queued);
        expect(states['q-loc'], QuoteSyncState.synced);
      },
    );
  });
}
