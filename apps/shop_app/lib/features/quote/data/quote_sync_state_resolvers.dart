// SHOP-ARCH (FIX-2 T-A): the outbox sync-state resolvers moved VERBATIM out
// of quote_receipt_models.dart — a presentation file must not carry Drift
// reads. The destination is the features/quote data layer; the models file
// re-exports both functions so every existing import site keeps compiling
// unedited (quote_receipt_page.dart export + quote_sync_state_test.dart pin).
import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/presentation/widgets/quote_receipt_models.dart';

/// Resolves the outbox state of one local quote. B11-6: a quote can carry
/// MULTIPLE outbox rows now (create + update ops)  the NEWEST row wins
/// (getSingleOrNull would throw on the second op). Q-FIX-10 (PM design
/// ruling): NO outbox row at all is not automatically queued  a
/// `serverId`-linked quote lives on the server (pull-origin, or
/// acked-then-cleaned) and reads synced; only a serverless row (a draft
/// that was never submitted) stays queued (the documented default).
Future<QuoteSyncState> resolveQuoteSyncState(
  AppDatabase db,
  CompanyConfig company,
  String quoteId,
) async {
  final rows =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.equals(quoteId),
          ))
          .get();
  if (rows.isEmpty) {
    // Q-FIX-10: ONE extra lookup resolves the row-less case honestly.
    final quote =
        await (db.select(db.quotes)..where(
              (t) =>
                  t.companyId.equals(company.companyId) &
                  t.id.equals(quoteId),
            ))
            .getSingleOrNull();
    return quote?.serverId != null
        ? QuoteSyncState.synced
        : quoteSyncStateFor(null);
  }
  rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return quoteSyncStateFor(rows.first.status);
}

/// TASK 34-P2: batched variant of [resolveQuoteSyncState] for list pages —
/// ONE outbox query for N quotes. Q-FIX-9: rows fold NEWEST-first (the
/// single variant's sort, mirrored  a quote with create+update ops used to
/// resolve from whichever row the query returned last). Q-FIX-10: ids with
/// NO outbox row resolve via ONE extra `id, server_id` quotes query 
/// serverId-linked → synced (pull-origin / acked-then-cleaned), else queued
/// (a never-submitted draft). Locally-submitted quotes keep their outbox
/// rows and resolve exactly as before.
Future<Map<String, QuoteSyncState>> resolveQuoteSyncStates(
  AppDatabase db,
  CompanyConfig company,
  Iterable<String> quoteIds,
) async {
  final ids = quoteIds.toList();
  if (ids.isEmpty) return const {};
  final rows =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.isIn(ids),
          ))
          .get();
  // Newest-first + putIfAbsent: with multiple rows per quote the FIRST
  // (newest) one wins  a plain map-literal fold would let the OLDEST
  // overwrite it.
  rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final out = <String, QuoteSyncState>{};
  final withRows = <String>{};
  for (final r in rows) {
    withRows.add(r.entityId);
    out.putIfAbsent(r.entityId, () => quoteSyncStateFor(r.status));
  }
  // Q-FIX-10: the row-less ids resolve through the serverId hint.
  final missing = [
    for (final id in ids)
      if (!withRows.contains(id)) id,
  ];
  if (missing.isNotEmpty) {
    final pulled =
        await (db.select(db.quotes)..where(
              (t) =>
                  t.companyId.equals(company.companyId) &
                  t.id.isIn(missing),
            ))
            .get();
    for (final q in pulled) {
      out[q.id] = q.serverId != null
          ? QuoteSyncState.synced
          : QuoteSyncState.queued;
    }
  }
  return out;
}
