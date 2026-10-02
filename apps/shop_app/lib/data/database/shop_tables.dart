import 'package:drift/drift.dart';

/// Domain tables for shop_app (tenant supplies). Checklist per table
/// (multitenancy.md §2): `company_id TEXT NOT NULL` + index, and — for every
/// syncable entity (sync-design.md §4/§6) — nullable `server_id` /
/// `server_updated_at` (ack link + master last-write-wins) and `deleted_at`
/// (soft delete is mandatory before any `acked` row disappears).
///
/// `quote_items` is the documented exception: detail rows ride NESTED inside
/// the quote's outbox payload (one outbox row per quote op), so they carry
/// no per-row server link — only `company_id` for isolation.

@TableIndex(name: 'products_company_idx', columns: {#companyId})
class Products extends Table {
  /// Local uuid v4 (stable across sync; server rows map via `server_id`).
  TextColumn get id => text()();

  TextColumn get companyId => text()();

  /// Store code from aladawyshop.com (unique per tenant, not global).
  TextColumn get code => text()();

  TextColumn get nameAr => text()();
  TextColumn get nameEn => text()();
  TextColumn get category => text()();

  /// EGP. Wholesale null = no wholesale tier (falls back to retail, T8).
  /// On the real shelf (D1: aladawyshop.com JSON-LD) 19 of 53 items carry a
  /// true wholesale tier (1.2–25% below retail); the rest price both tiers
  /// the same — bestSeller does NOT imply a lower wholesale (fóil 60/60).
  RealColumn get retailPrice => real()();
  RealColumn get wholesalePrice => real().nullable()();

  TextColumn get unit => text()();
  TextColumn get imagePath => text().withDefault(const Constant(''))();
  BoolColumn get bestSeller => boolean().withDefault(const Constant(false))();

  /// D1 columns from the real catalog (aladawyshop.com, JSON-LD, 2026-09-29):
  TextColumn get description => text().nullable()();

  /// Order floor from the store list (مثال كوب شاي: 20 باكو، بمضاعفات 10).
  IntColumn get minQty => integer().withDefault(const Constant(1))();
  IntColumn get qtyMultiple => integer().withDefault(const Constant(1))();

  /// 'جديد' badge on the real shelf.
  BoolColumn get isNew => boolean().withDefault(const Constant(false))();

  /// Product page on aladawyshop.com — provenance reference only.
  TextColumn get sourceUrl => text().nullable()();

  // ── sync link (sync-design.md §4 master entity) ──
  TextColumn get serverId => text().nullable()();
  IntColumn get serverUpdatedAt => integer().nullable()();
  IntColumn get deletedAt => integer().nullable()();

  /// Local epoch-ms write clock (orders pages, feeds future merges).
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {companyId, code},
  ];
}

@TableIndex(name: 'quotes_company_idx', columns: {#companyId})
class Quotes extends Table {
  TextColumn get id => text()();
  TextColumn get companyId => text()();

  /// `draft` | `sent` (lifecycle grows in T9 — no enum yet).
  TextColumn get status => text().withDefault(const Constant('draft'))();

  RealColumn get totalRetail => real().withDefault(const Constant(0))();
  RealColumn get totalWholesale => real().withDefault(const Constant(0))();

  IntColumn get createdAt => integer()();

  // ── sync link (sync-design.md §6 transactional entity) ──
  TextColumn get serverId => text().nullable()();
  IntColumn get serverUpdatedAt => integer().nullable()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// S-15 G1 (TASK CART-DRAFT): device-local draft-cart rows — the ONLY
/// persistence for the unsubmitted cart (PM P1: lightweight `cart_draft
/// (code, qty)`, NOT draft quote rows — history/receipt stay untouched).
/// Codes only: prices are re-resolved from the CURRENT shelf at restore
/// (PM P2) — a persisted price snapshot here would be a bug. Deliberately
/// NO company/user columns (approved deviation from the §2 checklist):
/// device-local + survives logout (PM P5); the binary IS the tenant.
/// Deleted only after submit success (quote_page `_send` → [CartCubit.clear]
/// fires solely on the post-`submitQuote` success path) — never on logout.
class CartDraft extends Table {
  /// Store code from aladawyshop.com (unique per tenant).
  TextColumn get code => text()();

  IntColumn get qty => integer()();

  /// Optional per-line note (T2b) — additive mirror of [QuoteItems.note].
  /// NULL when none, so pre-T2b draft rows load unchanged.
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {code};
}

@TableIndex(
  name: 'quote_items_company_quote_idx',
  columns: {#companyId, #quoteId},
)
class QuoteItems extends Table {
  TextColumn get id => text()();
  TextColumn get companyId => text()();

  TextColumn get quoteId => text().references(Quotes, #id)();
  TextColumn get productId => text()();

  IntColumn get qty => integer().withDefault(const Constant(1))();

  /// Unit price snapshot at add time (prices move; quotes don't).
  RealColumn get priceSnapshot => real()();

  /// Optional per-line free-text note (T2a) — NULL when none. Additive mirror
  /// of server `quote_items.note` (20261006000005); the receipt PDF renders
  /// it under the line item.
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
