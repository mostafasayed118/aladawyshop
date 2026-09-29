import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'package:shop_app/data/database/app_database.dart';

/// Master merge for the `products` pull scope (§5: server always wins).
///
/// Matches by `server_id`, falling back to the store `code` for rows seeded
/// locally before their first ack. Applies only when the incoming
/// `server_updated_at` is newer; a `deleted_at` record soft-deletes the row.
/// Runs inside the pull engine's transaction — plain statements, no tx here.
Future<void> applyProductRecords(
  AppDatabase db,
  CompanyConfig company,
  List<Map<String, dynamic>> records,
) async {
  for (final r in records) {
    final serverId = r['server_id'] as String?;
    final code = r['code'] as String?;
    if (serverId == null && code == null) continue;
    final incomingTs = (r['server_updated_at'] as num?)?.toInt();

    final existing = await (db.select(db.products)
          ..where((t) =>
              t.companyId.equals(company.companyId) &
              (serverId != null
                  ? t.serverId.equals(serverId)
                  : t.code.equals(code!))))
        .getSingleOrNull();

    if (r['deleted_at'] != null) {
      if (existing != null) {
        await (db.update(db.products)..where((t) => t.id.equals(existing.id))).write(
          ProductsCompanion(
            deletedAt: Value((r['deleted_at'] as num).toInt()),
            serverUpdatedAt: Value(incomingTs),
          ),
        );
      }
      continue;
    }
    if (existing != null) {
      final currentTs = existing.serverUpdatedAt;
      if (incomingTs == null || (currentTs != null && incomingTs <= currentTs)) continue;
      await (db.update(db.products)..where((t) => t.id.equals(existing.id))).write(
        ProductsCompanion(
          nameAr: Value((r['name_ar'] ?? existing.nameAr) as String),
          nameEn: Value((r['name_en'] ?? existing.nameEn) as String),
          category: Value((r['category'] ?? existing.category) as String),
          retailPrice: Value(((r['retail_price'] ?? existing.retailPrice) as num).toDouble()),
          wholesalePrice: Value(
              r['wholesale_price'] == null ? null : (r['wholesale_price'] as num).toDouble()),
          unit: Value((r['unit'] ?? existing.unit) as String),
          serverId: Value(serverId ?? existing.serverId),
          serverUpdatedAt: Value(incomingTs),
        ),
      );
    }
    // Unknown server rows for a known code are ignored (T7: no scraping —
    // the catalog is tenant-curated; the server never invents store codes).
  }
}
