import 'package:drift/drift.dart';

/// Domain tables for shop_app (tenant supplies). Checklist per table
/// (multitenancy.md §2): `company_id TEXT NOT NULL` + index, and  for every
/// syncable entity (sync-design.md §4/§6)  nullable `server_id` /
/// `server_updated_at` (ack link + master last-write-wins) and `deleted_at`
/// (soft delete is mandatory before any `acked` row disappears).
///
/// `quote_items` is the documented exception: detail rows ride NESTED inside
/// the quote's outbox payload (one outbox row per quote op), so they carry
/// no per-row server link  only `company_id` for isolation.

@TableIndex(name: 'products_company_idx', columns: {#companyId})
@TableIndex(
  name: 'products_company_server_idx',
  columns: {#companyId, #serverId},
)
class Products extends Table {
  /// Local uuid v4 (stable across sync; server rows map via `server_id`).
  TextColumn get id => text()();

  TextColumn get companyId => text()();

  /// Store code from aladawyshop.com (unique per tenant, not global).
  TextColumn get code => text()();

  TextColumn get nameAr => text()();
  TextColumn get nameEn => text()();
  TextColumn get category => text()();

  /// TINT-CODE (v12): stable non-text category key  the presentation tint
  /// ladder keys off THIS code, never the seeded Arabic name (data-as-key
  /// coupling: a renamed category keeps its code and its tint). Nullable =
  /// additive-safe for the pull applier (it doesn't write the column, so
  /// pulled rows stay NULL); rows whose category isn't one of the six seeded
  /// families stay NULL  unknown names never invent codes. The ONLY
  /// name→code mapping lives in app_database.dart (productCategoryCodeByName),
  /// shared by the v12 upgrade arm and the fresh-install seed.
  TextColumn get categoryCode => text().nullable()();

  /// EGP. Wholesale null = no wholesale tier (retail-only shape —
  /// pricingShape(W2) → retailOnly, never silently re-priced to retail).
  /// On the real shelf (website handoff, catalog.json) 19 of 53 items carry
  /// a true wholesale tier (1.2–25% below retail), 24 price both tiers the
  /// same and 10 carry NO wholesale tier  bestSeller does NOT imply a lower
  /// wholesale (foil 363 is retail-only).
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

  /// Product page on aladawyshop.com  provenance reference only.
  TextColumn get sourceUrl => text().nullable()();

  /// W3-DATA (v15): product options from the website (handoff catalog.json
  /// `options[]`)  colour/size/scent picks, price-independent (README
  /// §12.4). JSON-array TEXT encoding (mirrors notifications.payload):
  /// `[{"key":"size-1","ar":"صغير","en":"Small"},…]`. NULL = no options.
  /// Written by the fresh-install seed only  the pull applier carries no
  /// options yet (server contract out of scope), so seeded values survive
  /// pulls untouched.
  TextColumn get optionsJson => text().nullable()();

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
@TableIndex(name: 'quotes_company_server_idx', columns: {#companyId, #serverId})
@TableIndex(
  name: 'quotes_company_created_idx',
  columns: {#companyId, #createdAt},
)
class Quotes extends Table {
  TextColumn get id => text()();
  TextColumn get companyId => text()();

  /// `draft` | `sent` (lifecycle grows in T9  no enum yet).
  TextColumn get status => text().withDefault(const Constant('draft'))();

  RealColumn get totalRetail => real().withDefault(const Constant(0))();
  RealColumn get totalWholesale => real().withDefault(const Constant(0))();

  // B10-1: optional customer identity  nullable, old rows stay null; the
  // PDF cover and the history search are the readers.
  TextColumn get customerName => text().nullable()();
  TextColumn get customerPhone => text().nullable()();

  // B11-6: optional delivery texts  the server's update_quote writer owns
  // them; the pull mirrors them back (absent-safe applier). Nullable, old
  // rows stay null. NOT written by submitQuote (the cart draft carries the
  // delivery texts until the server round-trips them).
  TextColumn get deliveryAddress => text().nullable()();
  TextColumn get deliverySlot => text().nullable()();

  /// QUOTES-TIER (schema v17): the quote-level tier  mirrors the server
  /// `quotes.tier` column (TIER-BRIDGE 2026-10-07). NULL = legacy local row
  /// / pre-migration server page / server both-totals row (the
  /// unambiguous-only backfill skipped them)  the tier is then INFERRED
  /// (`resolveWholesale`); a stored value decides without the totals
  /// proximity guesswork.
  TextColumn get tier => text().nullable()();

  IntColumn get createdAt => integer()();

  // ── sync link (sync-design.md §6 transactional entity) ──
  TextColumn get serverId => text().nullable()();
  IntColumn get serverUpdatedAt => integer().nullable()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// S-15 G1 (TASK CART-DRAFT): device-local draft-cart rows  the ONLY
/// persistence for the unsubmitted cart (PM P1: lightweight `cart_draft
/// (code, qty)`, NOT draft quote rows  history/receipt stay untouched).
/// Codes only: prices are re-resolved from the CURRENT shelf at restore
/// (PM P2)  a persisted price snapshot here would be a bug. Deliberately
/// NO company/user columns (approved deviation from the §2 checklist):
/// device-local + survives logout (PM P5); the binary IS the tenant.
/// Deleted only after submit success (quote_page `_send` → [CartCubit.clear]
/// fires solely on the post-`submitQuote` success path)  never on logout.
class CartDraft extends Table {
  /// Store code from aladawyshop.com (unique per tenant).
  TextColumn get code => text()();

  IntColumn get qty => integer()();

  /// Optional per-line note (T2b)  additive mirror of [QuoteItems.note].
  /// NULL when none, so pre-T2b draft rows load unchanged.
  TextColumn get note => text().nullable()();

  /// Optional per-line tier (E4-PERLINE)  additive mirror of
  /// [QuoteItems.tier]. NULL = unstamped (pre-per-line rows load
  /// unchanged; pricing falls back to the strategy).
  TextColumn get tier => text().nullable()();

  @override
  Set<Column> get primaryKey => {code};
}

/// B11-1: quote-LEVEL draft (one row)  the fields that ride the whole cart,
/// not a line: coupon code + delivery texts + customer identity. Same
/// posture as [CartDraft]: device-local, no company/user columns (the
/// binary IS the tenant), survives logout, cleared ONLY on submit success.
/// Coupon is stored as its CODE  restore re-resolves it against the
/// server catalog (a persisted definition snapshot would be a bug, PM P2
/// logic: the server owns coupon truth). Null fields = unset; a missing
/// row = no quote-level draft at all.
class QuoteDraft extends Table {
  /// Pinned to 1  single-row table.
  IntColumn get id => integer()();

  TextColumn get couponCode => text().nullable()();

  TextColumn get deliveryAddress => text().nullable()();

  TextColumn get deliverySlotNote => text().nullable()();

  TextColumn get customerName => text().nullable()();

  TextColumn get customerPhone => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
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

  /// Optional per-line free-text note (T2a)  NULL when none. Additive mirror
  /// of server `quote_items.note` (20261006000005); the receipt PDF renders
  /// it under the line item.
  TextColumn get note => text().nullable()();

  /// E4-PERLINE: the line's resolved tier snapshot ('retail'|'wholesale')
  ///  additive mirror of server `quote_items.tier` (20261012090000).
  /// NULL = legacy row (pre-per-line; the presentation infers from the
  /// snapshot sum).
  TextColumn get tier => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// NOTIF N-DATA (schema v14): mirror of public.notifications  a CACHE only
/// (the server is the source of truth; RLS `user_id = auth.uid()` gates every
/// read). Column shapes mirror the server exactly: epoch-ms bigint stamps as
/// local ints, jsonb `payload` rides as its TEXT encoding, and `company_id`
/// is nullable exactly like the server column (RLS keys on user_id alone).
/// Writers: the sync transport (server fetch) and the realtime feed  the
/// only local-to-server write is the read receipt via the
/// `mark_notifications_read` RPC, never a direct table write.
@DataClassName('NotificationRow')
@TableIndex(
  name: 'notifications_user_created_idx',
  columns: {#userId, #createdAt},
)
class Notifications extends Table {
  /// Server uuid PK.
  TextColumn get id => text()();

  TextColumn get companyId => text().nullable()();

  TextColumn get userId => text()();

  /// 'quote_submitted' today  the string is the UI discriminator; no enum
  /// yet (mirrors the server's free-form type column).
  TextColumn get type => text()();

  /// jsonb mirrored as TEXT (its JSON encoding; the server default '{}'
  /// rides along). The consumer decodes per [NotificationRow.payload].
  TextColumn get payload => text().withDefault(const Constant('{}'))();

  /// Epoch-ms read receipt; NULL = unread (server bigint NULL).
  IntColumn get readAt => integer().nullable()();

  /// Epoch-ms creation stamp (server bigint).
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
