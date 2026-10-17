import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';

/// Transactional merge for the `quotes` pull scope (sync-design §5, TASK
/// QUOTES-PULL). Server rows land in the SAME local `quotes`/`quote_items`
/// tables the receipt + history pages read  a pulled quote shows up in
/// history with no UI change.
///
/// Merge rule (§5 transactional): UPSERT BY `server_id`, SKIPPING anything
/// the page-scoped outbox probe flags as unacked (Q-FIX-23: ONE IN-query
/// mirroring `OutboxService.hasPendingOutbox`'s predicate  local is newer
/// until the server acks this device's push). Twin resolution, in order:
///   1. `quotes.server_id == <server id>` (hard link),
///   2. `quotes.id == <server id>`  the push path creates the server row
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
///  plain statements, no tx here.
Future<void> applyQuoteRecords(
  AppDatabase db,
  CompanyConfig company,
  OutboxService outbox,
  List<Map<String, dynamic>> records,
) async {
  if (records.isEmpty) return;
  // TASK 34-P1: ONE products scan per BATCH  the server→local id map used
  // to be rebuilt inside every _replaceItems (a full products re-read per
  // quote; an N-quote page paid N shelf scans). AUD7-4: the scan itself is
  // now narrowed to the page's REFERENCED server product ids (was: the
  // whole company shelf per pull batch).
  final byServerProductId = await _loadServerProductIdMap(
    db,
    company,
    _referencedServerProductIds(records),
  );

  // audit 2026-10-05: ONE quotes existence select per key-set per PAGE
  // (was: two indexed SELECTs per row  a ~100-row page paid ~200 selects).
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
          '"$sid"  data-model assumption broken',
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
          '"${row.id}"  data-model assumption broken',
        );
      }
      byId[row.id] = row;
    }
  }

  // Q-FIX-23: ONE outbox IN-query per PAGE (was: one hasPendingOutbox
  // SELECT per twin row). The predicate mirrors OutboxService.hasPendingOutbox
  // exactly  same tenant + entityType, any status except acked  so the
  // unacked-skip decision below is identical, just precomputed.
  final blockedLocalIds = await _pendingOutboxEntityIds(db, company, {
    ...byServerId.values.map((q) => q.id),
    ...byId.values.map((q) => q.id),
  });

  for (final r in records) {
    // Q-FIX-22: same guard as every other server-sourced cell  a malformed
    // server_id degrades to null and takes the skip below, instead of a cast
    // throw killing the whole pull page (cursor never advances, pull dies
    // on replay). Well-formed data: identical value.
    final serverId = _serverStr(r['server_id']);
    if (serverId == null || serverId.isEmpty) continue;
    final incomingTs = _serverInt(r['server_updated_at']);

    // Local twin from the batch maps (hard server link, then push-path id).
    var existing = byServerId[serverId] ?? byId[serverId];

    // §5: local is newer until acked  never overwrite a row this device
    // still owns (its pending/failed/syncing push would be clobbered).
    if (existing != null && blockedLocalIds.contains(existing.id)) {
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
          // S-FIX-17: totals + status are ABSENT-SAFE (containsKey gating,
          // the customer/delivery mirror below)  a legacy page without the
          // keys must NOT wipe local values with 0/'sent'. PRESENT-but-bad
          // values still degrade exactly as the Q-FIX-22 guard test pins.
          status: r.containsKey('status')
              ? Value(_serverStr(r['status']) ?? existing.status)
              : const Value.absent(),
          totalRetail: r.containsKey('total_retail')
              ? Value(_serverDouble(r['total_retail'], 0))
              : const Value.absent(),
          totalWholesale: r.containsKey('total_wholesale')
              ? Value(_serverDouble(r['total_wholesale'], 0))
              : const Value.absent(),
          // QUOTES-TIER (v17): the quote-level tier  same absent-safe rule
          // as the identity mirrors: an ABSENT key keeps the local value; a
          // PRESENT key overwrites (server-null/legacy both-totals row IS
          // the truth  the tier falls back to inference again).
          tier: r.containsKey('tier')
              ? Value(_serverTier(r['tier']))
              : const Value.absent(),
          deletedAt: Value(_serverInt(r['deleted_at'])),
          // B10-1: customer identity  ABSENT-SAFE: a page from a
          // pre-migration server row (key missing) must NOT wipe a local
          // value; only a PRESENT key (null or string) overwrites.
          customerName: r.containsKey('customer_name')
              ? Value(_serverStr(r['customer_name']))
              : const Value.absent(),
          customerPhone: r.containsKey('customer_phone')
              ? Value(_serverStr(r['customer_phone']))
              : const Value.absent(),
          // B11-6: delivery texts  same absent-safe rule as customer.
          deliveryAddress: r.containsKey('delivery_address')
              ? Value(_serverStr(r['delivery_address']))
              : const Value.absent(),
          deliverySlot: r.containsKey('delivery_slot')
              ? Value(_serverStr(r['delivery_slot']))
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
/// once per batch and shared by every quote's detail-page merge. AUD7-4:
/// reads ONLY the [serverProductIds] the page's items reference — lookups
/// outside the set were always misses (items keep the raw id as fallback),
/// so results are identical to the former whole-shelf scan.
Future<Map<String, String>> _loadServerProductIdMap(
  AppDatabase db,
  CompanyConfig company,
  Set<String> serverProductIds,
) async {
  final byServerProductId = <String, String>{};
  if (serverProductIds.isEmpty) return byServerProductId;
  final query = db.select(db.products)
    ..where(
      (t) =>
          t.companyId.equals(company.companyId) &
          t.serverId.isIn(serverProductIds),
    );
  for (final p in await query.get()) {
    final sid = p.serverId;
    if (sid != null && sid.isNotEmpty) byServerProductId[sid] = p.id;
  }
  return byServerProductId;
}

/// AUD7-4: the server product ids referenced by this page's quote_items —
/// guards mirror [_replaceItems] exactly (non-List items, non-Map rows,
/// non-string or empty product_id all skipped).
Set<String> _referencedServerProductIds(List<Map<String, dynamic>> records) {
  final ids = <String>{};
  for (final r in records) {
    final rawItems = r['quote_items'];
    if (rawItems is! List) continue;
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final pid = raw['product_id'];
      if (pid is String && pid.isNotEmpty) ids.add(pid);
    }
  }
  return ids;
}

/// Q-FIX-22: type guards for SERVER-SOURCED values  one malformed cell must
/// degrade to the field default instead of killing the whole pull page (a
/// cast throw inside apply fails the page WITHOUT advancing the cursor →
/// the whole pull dies on replay). Well-formed data: identical values.
String? _serverStr(Object? v) => v is String ? v : null;
int? _serverInt(Object? v) => v is num ? v.toInt() : null;
double _serverDouble(Object? v, double fallback) =>
    v is num ? v.toDouble() : fallback;

/// E4-PERLINE: server-sourced per-line tier (2026-10-12)  ONLY the two
/// canonical strings apply; absent key / JSON-null / malformed (non-string
/// or off-value) degrades to null (unstamped), mirroring the note mapping.
String? _serverTier(Object? v) =>
    v is String && (v == 'retail' || v == 'wholesale') ? v : null;

/// Q-FIX-23: batched shape of OutboxService.hasPendingOutbox  ONE IN-query
/// for the page's local twin ids instead of one SELECT per row. The
/// predicate mirrors the service exactly: same tenant, entityType 'quote',
/// any status except acked (pending/failed/syncing all block the overwrite).
Future<Set<String>> _pendingOutboxEntityIds(
  AppDatabase db,
  CompanyConfig company,
  Set<String> entityIds,
) async {
  if (entityIds.isEmpty) return const {};
  final query = db.selectOnly(db.syncOutbox)
    ..addColumns([db.syncOutbox.entityId])
    ..where(
      db.syncOutbox.companyId.equals(company.companyId) &
          db.syncOutbox.entityType.equals('quote') &
          db.syncOutbox.status.equals(OutboxStatus.acked.name).not() &
          db.syncOutbox.entityId.isIn(entityIds),
    );
  final out = <String>{};
  for (final row in await query.get()) {
    final id = row.read(db.syncOutbox.entityId);
    if (id != null) out.add(id);
  }
  return out;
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
          status: Value(_serverStr(r['status']) ?? 'sent'),
          totalRetail: Value(_serverDouble(r['total_retail'], 0)),
          totalWholesale: Value(_serverDouble(r['total_wholesale'], 0)),
          // QUOTES-TIER (v17): the quote-level tier rides the insert
          // (absent key / JSON null -> null  nothing local to protect).
          tier: Value(_serverTier(r['tier'])),
          createdAt:
              _serverInt(r['created_at']) ??
              DateTime.now().millisecondsSinceEpoch,
          // B10-1: customer identity rides the insert (absent key -> null
          //  a fresh insert has nothing local to protect).
          customerName: Value(_serverStr(r['customer_name'])),
          customerPhone: Value(_serverStr(r['customer_phone'])),
          // B11-6: delivery texts ride the insert (absent key -> null).
          deliveryAddress: Value(_serverStr(r['delivery_address'])),
          deliverySlot: Value(_serverStr(r['delivery_slot'])),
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

  // Q-FIX-23: one drift batch for the page's item inserts (the submit
  // path's batch shape  quote_service.dart) instead of one insert per item;
  // a batch commits with the enclosing pull transaction, so atomicity is
  // unchanged.
  await db.batch((b) {
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final serverProductId = raw['product_id'];
      if (serverProductId is! String || serverProductId.isEmpty) continue;
      final rawItemId = raw['id'];
      b.insert(
        db.quoteItems,
        QuoteItemsCompanion.insert(
          id: rawItemId is String && rawItemId.isNotEmpty
              ? rawItemId
              : const Uuid().v4(),
          companyId: company.companyId,
          quoteId: quoteId,
          productId: byServerProductId[serverProductId] ?? serverProductId,
          qty: Value(_serverInt(raw['qty']) ?? 1),
          priceSnapshot: _serverDouble(raw['price_snapshot'], 0),
          // T2a: optional per-line note rides the pull page verbatim
          // (absent key -> null  legacy pages keep working).
          note: Value(_serverStr(raw['note'])),
          // E4-PERLINE: the line's tier rides the pull  same absent-safe
          // shape as note; ONLY 'retail'/'wholesale' accepted (else null).
          tier: Value(_serverTier(raw['tier'])),
        ),
      );
    }
  });
}
