import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';

/// Transactional merge for the `quotes` pull scope (sync-design §5, TASK
/// QUOTES-PULL). Server rows land in the SAME local `quotes`/`quote_items`
/// tables the receipt + history pages read — a pulled quote shows up in
/// history with no UI change.
///
/// Merge rule (§5 transactional): UPSERT BY `server_id`, SKIPPING anything
/// [OutboxService.hasPendingOutbox] flags as unacked — local is newer until
/// the server acks this device's push. Twin resolution, in order:
///   1. `quotes.server_id == <server id>` (hard link),
///   2. `quotes.id == <server id>` — the push path creates the server row
///      with the payload's `quote_id`, so a quote pushed from THIS device
///      matches by primary key even before `server_id` is backfilled.
///
/// A quote with no local twin is inserted fresh (id = server id) together
/// with its embedded `quote_items` page; a known twin is updated only when
/// the incoming `server_updated_at` is strictly newer (same guard as the
/// products master merge). Item `product_id` arrives as the SERVER product
/// id and is resolved to the local shelf row via `products.server_id`,
/// falling back to the raw server id (the receipt renders those as '—').
///
/// Runs inside the pull engine's transaction (cursor + apply commit as one)
/// — plain statements, no tx here.
Future<void> applyQuoteRecords(
  AppDatabase db,
  CompanyConfig company,
  OutboxService outbox,
  List<Map<String, dynamic>> records,
) async {
  if (records.isEmpty) return;
  // TASK 34-P1: ONE products scan per BATCH — the server→local id map used
  // to be rebuilt inside every _replaceItems (a full products re-read per
  // quote; an N-quote page paid N shelf scans).
  final byServerProductId = await _loadServerProductIdMap(db, company);

  // audit 2026-10-05: ONE quotes existence select per key-set per PAGE
  // (was: two indexed SELECTs per row — a ~100-row page paid ~200 selects).
  // Twin resolution order per row is unchanged: hard server link first,
  // then the push-path id match.
  final serverIds = <String>{
    for (final r in records)
      if (r['server_id'] is String && (r['server_id'] as String).isNotEmpty)
        r['server_id'] as String,
  };
  final byServerId = <String, Quote>{};
  final byId = <String, Quote>{};
  if (serverIds.isNotEmpty) {
    final serverLinkQuery = db.select(db.quotes)
      ..where(
        (t) =>
            t.companyId.equals(company.companyId) & t.serverId.isIn(serverIds),
      );
    for (final row in await serverLinkQuery.get()) {
      final sid = row.serverId;
      if (sid == null) continue;
      if (byServerId.containsKey(sid)) {
        throw StateError(
          'quote_pull_applier: duplicate local quotes.server_id '
          '"$sid" — data-model assumption broken',
        );
      }
      byServerId[sid] = row;
    }
    final idQuery = db.select(db.quotes)
      ..where(
        (t) => t.companyId.equals(company.companyId) & t.id.isIn(serverIds),
      );
    for (final row in await idQuery.get()) {
      if (byId.containsKey(row.id)) {
        throw StateError(
          'quote_pull_applier: duplicate local quotes.id '
          '"${row.id}" — data-model assumption broken',
        );
      }
      byId[row.id] = row;
    }
  }

  for (final r in records) {
    final serverId = r['server_id'] as String?;
    if (serverId == null || serverId.isEmpty) continue;
    final incomingTs = (r['server_updated_at'] as num?)?.toInt();

    // Local twin from the batch maps (hard server link, then push-path id).
    var existing = byServerId[serverId] ?? byId[serverId];

    // §5: local is newer until acked — never overwrite a row this device
    // still owns (its pending/failed/syncing push would be clobbered).
    if (existing != null &&
        await outbox.hasPendingOutbox(
          entityType: 'quote',
          entityId: existing.id,
        )) {
      continue;
    }

    if (existing == null) {
      if (r['deleted_at'] != null) continue; // tombstone for an unknown row
      await _insertServerQuote(
        db,
        company,
        serverId,
        incomingTs,
        r,
        byServerProductId,
      );
    } else {
      final current = existing.serverUpdatedAt;
      if (incomingTs == null || (current != null && incomingTs <= current)) {
        continue;
      }
      await (db.update(
        db.quotes,
      )..where((t) => t.id.equals(existing.id))).write(
        QuotesCompanion(
          status: Value((r['status'] as String?) ?? existing.status),
          totalRetail: Value((((r['total_retail'] as num?) ?? 0)).toDouble()),
          totalWholesale: Value(
            (((r['total_wholesale'] as num?) ?? 0)).toDouble(),
          ),
          deletedAt: Value((r['deleted_at'] as num?)?.toInt()),
          // B10-1: customer identity — ABSENT-SAFE: a page from a
          // pre-migration server row (key missing) must NOT wipe a local
          // value; only a PRESENT key (null or string) overwrites.
          customerName: r.containsKey('customer_name')
              ? Value(r['customer_name'] as String?)
              : const Value.absent(),
          customerPhone: r.containsKey('customer_phone')
              ? Value(r['customer_phone'] as String?)
              : const Value.absent(),
          // B11-6: delivery texts — same absent-safe rule as customer.
          deliveryAddress: r.containsKey('delivery_address')
              ? Value(r['delivery_address'] as String?)
              : const Value.absent(),
          deliverySlot: r.containsKey('delivery_slot')
              ? Value(r['delivery_slot'] as String?)
              : const Value.absent(),
          serverId: Value(serverId),
          serverUpdatedAt: Value(incomingTs),
        ),
      );
      await _replaceItems(
        db,
        company,
        serverId,
        r['quote_items'],
        byServerProductId,
      );
    }
  }
}

/// Server product id -> local shelf id (products.server_id link), computed
/// once per batch and shared by every quote's detail-page merge.
Future<Map<String, String>> _loadServerProductIdMap(
  AppDatabase db,
  CompanyConfig company,
) async {
  final byServerProductId = <String, String>{};
  for (final p in await (db.select(
    db.products,
  )..where((t) => t.companyId.equals(company.companyId))).get()) {
    final sid = p.serverId;
    if (sid != null && sid.isNotEmpty) byServerProductId[sid] = p.id;
  }
  return byServerProductId;
}

Future<void> _insertServerQuote(
  AppDatabase db,
  CompanyConfig company,
  String serverId,
  int? incomingTs,
  Map<String, dynamic> r,
  Map<String, String> byServerProductId,
) async {
  await db
      .into(db.quotes)
      .insert(
        QuotesCompanion.insert(
          id: serverId,
          companyId: company.companyId,
          status: Value((r['status'] as String?) ?? 'sent'),
          totalRetail: Value((((r['total_retail'] as num?) ?? 0)).toDouble()),
          totalWholesale: Value(
            (((r['total_wholesale'] as num?) ?? 0)).toDouble(),
          ),
          createdAt:
              (r['created_at'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
          // B10-1: customer identity rides the insert (absent key -> null
          // — a fresh insert has nothing local to protect).
          customerName: Value(r['customer_name'] as String?),
          customerPhone: Value(r['customer_phone'] as String?),
          // B11-6: delivery texts ride the insert (absent key -> null).
          deliveryAddress: Value(r['delivery_address'] as String?),
          deliverySlot: Value(r['delivery_slot'] as String?),
          serverId: Value(serverId),
          serverUpdatedAt: Value(incomingTs),
        ),
      );
  await _replaceItems(
    db,
    company,
    serverId,
    r['quote_items'],
    byServerProductId,
  );
}

/// Detail rows re-sync wholesale from the server page: delete-then-insert is
/// idempotent under cursor replays and matches the server ledger exactly.
/// Item ids reuse the server item uuid when present. Product ids resolve
/// through the batch-scoped [byServerProductId] map (TASK 34-P1).
Future<void> _replaceItems(
  AppDatabase db,
  CompanyConfig company,
  String quoteId,
  Object? rawItems,
  Map<String, String> byServerProductId,
) async {
  await (db.delete(db.quoteItems)..where(
        (t) =>
            t.companyId.equals(company.companyId) & t.quoteId.equals(quoteId),
      ))
      .go();
  if (rawItems is! List) return;

  for (final raw in rawItems) {
    if (raw is! Map) continue;
    final serverProductId = raw['product_id'];
    if (serverProductId is! String || serverProductId.isEmpty) continue;
    final rawItemId = raw['id'];
    await db
        .into(db.quoteItems)
        .insert(
          QuoteItemsCompanion.insert(
            id: rawItemId is String && rawItemId.isNotEmpty
                ? rawItemId
                : const Uuid().v4(),
            companyId: company.companyId,
            quoteId: quoteId,
            productId: byServerProductId[serverProductId] ?? serverProductId,
            qty: Value(((raw['qty'] as num?) ?? 1).toInt()),
            priceSnapshot: (((raw['price_snapshot'] as num?) ?? 0)).toDouble(),
            // T2a: optional per-line note rides the pull page verbatim
            // (absent key -> null — legacy pages keep working).
            note: Value(raw['note'] as String?),
          ),
        );
  }
}
