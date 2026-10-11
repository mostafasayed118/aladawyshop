import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'package:shop_app/data/database/app_database.dart';

/// Master merge for the `products` pull scope (§5: server always wins).
///
/// Matching (T7): a local row is found by `server_id` when it already has one,
/// and otherwise by the tenant-unique store `code`. The code fallback is what
/// links a freshly seeded row (seeded locally, so `server_id` is NULL) to its
/// server twin on the FIRST pull; without it every incoming row would look
/// "unknown" and be dropped. On a match we backfill `server_id`, upgrading the
/// link from the soft `code` key to the hard server key.
///
/// Applies only when the incoming `server_updated_at` is newer (S-FIX-15:
/// the SAME gate covers both the tombstone and the live path  a stale
/// tombstone can never clobber a newer local row, and a server-side RESTORE
/// clears the local tombstone via the live path's `deletedAt: Value(null)`).
/// Server-sourced values read through type guards (S-FIX-14, the exact
/// sibling pattern of quote_pull_applier.dart's Q-FIX-22): one malformed
/// cell degrades to the field fallback instead of killing the whole pull
/// page. Runs inside the pull engine's transaction  plain statements, no
/// tx here.
Future<void> applyProductRecords(
  AppDatabase db,
  CompanyConfig company,
  List<Map<String, dynamic>> records,
) async {
  // audit 2026-10-05: ONE existence select per key-set per PAGE (was: one
  // indexed SELECT per row per key  a ~100-row page paid 100-200 selects).
  // Same resolution order per row: hard server link first, then the
  // tenant-unique store code.
  final serverIds = <String>{
    for (final r in records)
      if (r['server_id'] is String) r['server_id'] as String,
  };
  final codes = <String>{
    for (final r in records)
      if (r['code'] is String) r['code'] as String,
  };
  final byServerId = <String, Product>{};
  final byCode = <String, Product>{};
  if (serverIds.isNotEmpty) {
    final query = db.select(db.products)
      ..where(
        (t) =>
            t.companyId.equals(company.companyId) & t.serverId.isIn(serverIds),
      );
    for (final row in await query.get()) {
      final sid = row.serverId;
      if (sid == null) continue;
      if (byServerId.containsKey(sid)) {
        throw StateError(
          'product_pull_mapper: duplicate local products.server_id '
          '"$sid"  data-model assumption broken',
        );
      }
      byServerId[sid] = row;
    }
  }
  if (codes.isNotEmpty) {
    final query = db.select(
      db.products,
    )..where((t) => t.companyId.equals(company.companyId) & t.code.isIn(codes));
    for (final row in await query.get()) {
      if (byCode.containsKey(row.code)) {
        throw StateError(
          'product_pull_mapper: duplicate local products.code '
          '"${row.code}"  data-model assumption broken',
        );
      }
      byCode[row.code] = row;
    }
  }

  for (final r in records) {
    // S-FIX-14: server-sourced values through type guards, never raw casts
    // (a cast throw inside apply fails the page WITHOUT advancing the
    // cursor  the whole pull dies on replay).
    final serverId = _serverStr(r['server_id']);
    final code = _serverStr(r['code']);
    if (serverId == null && code == null) continue;
    final incomingTs = _serverInt(r['server_updated_at']);

    // Resolve the local twin from the batch maps (same order as before:
    // prefer the hard server link, fall back to the tenant-unique store
    // code  covers rows seeded before their first pull).
    Product? existing;
    if (serverId != null) {
      existing = byServerId[serverId];
    }
    if (existing == null && code != null) {
      existing = byCode[code];
    }
    if (existing == null) continue; // no local twin -> nothing to merge into

    // S-FIX-15: ONE newer-ts gate shared by BOTH paths  the tombstone
    // branch used to apply unguarded, so a stale tombstone could clobber a
    // newer live local row.
    final currentTs = existing.serverUpdatedAt;
    if (incomingTs == null || (currentTs != null && incomingTs <= currentTs)) {
      continue;
    }

    final deletedTs = _serverInt(r['deleted_at']);
    if (deletedTs != null) {
      await (db.update(
        db.products,
      )..where((t) => t.id.equals(existing!.id))).write(
        ProductsCompanion(
          deletedAt: Value(deletedTs),
          serverUpdatedAt: Value(incomingTs),
        ),
      );
      continue;
    }

    await (db.update(
      db.products,
    )..where((t) => t.id.equals(existing!.id))).write(
      ProductsCompanion(
        nameAr: Value(_serverStr(r['name_ar']) ?? existing.nameAr),
        nameEn: Value(_serverStr(r['name_en']) ?? existing.nameEn),
        category: Value(_serverStr(r['category']) ?? existing.category),
        retailPrice: Value(
          _serverDouble(r['retail_price'], existing.retailPrice),
        ),
        wholesalePrice: Value(_serverDoubleOrNull(r['wholesale_price'])),
        unit: Value(_serverStr(r['unit']) ?? existing.unit),
        // Backfill/refresh the hard link (code fallback match upgrades to id).
        serverId: Value(serverId ?? existing.serverId),
        serverUpdatedAt: Value(incomingTs),
        bestSeller: Value(
          _serverBool(r['best_seller']) ?? existing.bestSeller,
        ),
        isNew: Value(_serverBool(r['is_new']) ?? existing.isNew),
        imagePath: Value(_serverStr(r['image_path']) ?? existing.imagePath),
        description: Value(
          _serverStr(r['description']) ?? existing.description,
        ),
        minQty: Value(_serverInt(r['min_qty']) ?? existing.minQty),
        qtyMultiple: Value(
          _serverInt(r['qty_multiple']) ?? existing.qtyMultiple,
        ),
        // S-FIX-15: a live record means the server UN-deleted the row 
        // clear the local tombstone (quotes-applier revive mirror).
        deletedAt: const Value(null),
      ),
    );
  }
}

/// S-FIX-14: type guards for SERVER-SOURCED values  the exact sibling
/// pattern of quote_pull_applier.dart (Q-FIX-22). One malformed cell must
/// degrade to the field fallback instead of killing the whole pull page
/// (a cast throw inside apply fails the page WITHOUT advancing the cursor).
/// Well-formed data: identical values.
String? _serverStr(Object? v) => v is String ? v : null;
int? _serverInt(Object? v) => v is num ? v.toInt() : null;
double? _serverDoubleOrNull(Object? v) => v is num ? v.toDouble() : null;
double _serverDouble(Object? v, double fallback) =>
    v is num ? v.toDouble() : fallback;
bool? _serverBool(Object? v) => v is bool ? v : null;
