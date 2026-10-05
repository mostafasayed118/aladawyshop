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
/// Applies only when the incoming `server_updated_at` is newer; a `deleted_at`
/// record soft-deletes the row. Runs inside the pull engine's transaction —
/// plain statements, no tx here.
Future<void> applyProductRecords(
  AppDatabase db,
  CompanyConfig company,
  List<Map<String, dynamic>> records,
) async {
  // audit 2026-10-05: ONE existence select per key-set per PAGE (was: one
  // indexed SELECT per row per key — a ~100-row page paid 100-200 selects).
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
          '"$sid" — data-model assumption broken',
        );
      }
      byServerId[sid] = row;
    }
  }
  if (codes.isNotEmpty) {
    final query = db.select(db.products)
      ..where(
        (t) => t.companyId.equals(company.companyId) & t.code.isIn(codes),
      );
    for (final row in await query.get()) {
      if (byCode.containsKey(row.code)) {
        throw StateError(
          'product_pull_mapper: duplicate local products.code '
          '"${row.code}" — data-model assumption broken',
        );
      }
      byCode[row.code] = row;
    }
  }

  for (final r in records) {
    final serverId = r['server_id'] as String?;
    final code = r['code'] as String?;
    if (serverId == null && code == null) continue;
    final incomingTs = (r['server_updated_at'] as num?)?.toInt();

    // Resolve the local twin from the batch maps (same order as before:
    // prefer the hard server link, fall back to the tenant-unique store
    // code — covers rows seeded before their first pull).
    Product? existing;
    if (serverId != null) {
      existing = byServerId[serverId];
    }
    if (existing == null && code != null) {
      existing = byCode[code];
    }
    if (existing == null) continue; // no local twin -> nothing to merge into

    if (r['deleted_at'] != null) {
      await (db.update(
        db.products,
      )..where((t) => t.id.equals(existing!.id))).write(
        ProductsCompanion(
          deletedAt: Value((r['deleted_at'] as num).toInt()),
          serverUpdatedAt: Value(incomingTs),
        ),
      );
      continue;
    }

    final currentTs = existing.serverUpdatedAt;
    if (incomingTs == null || (currentTs != null && incomingTs <= currentTs)) {
      continue;
    }

    await (db.update(
      db.products,
    )..where((t) => t.id.equals(existing!.id))).write(
      ProductsCompanion(
        nameAr: Value((r['name_ar'] ?? existing.nameAr) as String),
        nameEn: Value((r['name_en'] ?? existing.nameEn) as String),
        category: Value((r['category'] ?? existing.category) as String),
        retailPrice: Value(
          ((r['retail_price'] ?? existing.retailPrice) as num).toDouble(),
        ),
        wholesalePrice: Value(
          r['wholesale_price'] == null
              ? null
              : (r['wholesale_price'] as num).toDouble(),
        ),
        unit: Value((r['unit'] ?? existing.unit) as String),
        // Backfill/refresh the hard link (code fallback match upgrades to id).
        serverId: Value(serverId ?? existing.serverId),
        serverUpdatedAt: Value(incomingTs),
        bestSeller: Value((r['best_seller'] ?? existing.bestSeller) as bool),
        isNew: Value((r['is_new'] ?? existing.isNew) as bool),
        imagePath: Value((r['image_path'] ?? existing.imagePath) as String),
        description: Value(
          (r['description'] ?? existing.description) as String?,
        ),
        minQty: Value(((r['min_qty'] ?? existing.minQty) as num).toInt()),
        qtyMultiple: Value(
          ((r['qty_multiple'] ?? existing.qtyMultiple) as num).toInt(),
        ),
      ),
    );
  }
}
