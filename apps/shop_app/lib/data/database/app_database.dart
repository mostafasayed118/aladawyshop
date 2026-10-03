import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'shop_tables.dart';

part 'app_database.g.dart';

/// SHOP-DIP-2: core's sync_outbox_push_idx, single-sourced here — onCreate
/// and the v11 backfill arm below share this ONE definition. The doc comment
/// in onCreate explains why the codegen can't carry it (core's only instance
/// is late-final-bound to a SyncDb — not importable here).
///
/// Idempotency (SHOP-DBINDEX-2): the SQL carries SQLite's native
/// `IF NOT EXISTS` clause — drift 2.35.1's `Migrator.createIndex` executes
/// the Index's stored statement VERBATIM (migration.dart:412 →
/// entities.dart:63: the constructor keeps `createStatementsByDialect` as
/// given; drift injects no `IF NOT EXISTS`), so the guard must live in the
/// SQL we hand it (sqlite.org/lang_createindex.html).
final Index syncOutboxPushIdx = Index(
  'sync_outbox_push_idx',
  'CREATE INDEX IF NOT EXISTS sync_outbox_push_idx '
      'ON sync_outbox (company_id, status, created_at)',
);

/// ONE database for shop_app: sync schema (from core) + domain tables on a
/// single connection — quote + outbox commit in one transaction (T9), and
/// PullEngine's cursor advances in the same tx as the domain apply.
///
/// Wiring: `extends _$AppDatabase` (domain codegen) + `implements
/// SyncSchemaDb` (core's narrow sync contract — see its doc for why plain
/// `extends SyncDb` is impossible). The sync table implementations are
/// core's own (`$SyncOutboxTable(this)`), so DDL stays single-sourced.
@DriftDatabase(tables: [Products, Quotes, QuoteItems, CartDraft, QuoteDraft])
class AppDatabase extends _$AppDatabase implements SyncSchemaDb {
  AppDatabase(super.executor);

  @override
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);

  @override
  late final $SyncMetaTable syncMeta = $SyncMetaTable(this);

  /// v1 = sync tables only (core baseline), v2 adds the three domain tables,
  /// v3 = D1 real-catalog columns (image → image_path rename + description,
  /// min_qty, qty_multiple, is_new, source_url),
  /// v4 = composite pull cursor (`sync_meta.last_pull_id`, core SyncDb v2),
  /// v5 = draft-cart durability (S-15 G1): additive `cart_draft(code, qty)`,
  /// v6 = per-line note (T2a): additive nullable `quote_items.note`,
  /// v7 = draft note (T2b): additive nullable `cart_draft.note`,
  /// v8 = customer identity (B10-1): additive nullable `quotes.customer_name`
  ///      + `quotes.customer_phone` — pure addition, no rewrites.
  /// v9 = quote-level draft (B11-1): additive single-row `quote_draft`
  ///      (coupon code + delivery texts + customer identity) — pure addition.
  /// v10 (B11-6): nullable `delivery_address`/`delivery_slot` on quotes —
  ///      the server-side edit (update_quote) writes them and the pull
  ///      mirrors them back; nullable, old rows stay null. Pure addition.
  /// v11 (SHOP-DBINDEX-2): NO schema change — backfills the 4 indexes for
  ///      installs that upgraded past the `from < 2` arm (every install
  ///      predating SHOP-DBINDEX reached v10 with NONE of them).
  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(syncOutbox);
      await m.createTable(syncMeta);
      // SHOP-DIP-2 (CORE-DBINDEX fallback): core declares sync_outbox_push_idx
      // on SyncOutbox (@TableIndex, core sync_db.dart) but its only instance
      // is late-final-bound to a SyncDb — not importable here — and our
      // codegen emits no index for the manually-bound sync tables. createTable
      // does NOT create @TableIndex indexes (same gap SHOP-DBINDEX closed for
      // the shop tables below), so the index is created explicitly from the
      // ONE shared top-level definition above (also used by the v11 arm).
      await m.createIndex(syncOutboxPushIdx);
      await m.createTable(products);
      await m.createTable(quotes);
      await m.createTable(quoteItems);
      await m.createTable(cartDraft);
      await m.createTable(quoteDraft);
      // SHOP-DBINDEX (GROUP-HARDEN G2): the migrator's createTable does NOT
      // create @TableIndex-declared indexes (verified in drift's
      // migration.dart) — fresh installs silently lacked ALL of them. Every
      // declared index is created explicitly here and in the v2 upgrade arm
      // below (the only other place these tables are created fresh).
      await m.createIndex(productsCompanyIdx);
      await m.createIndex(quotesCompanyIdx);
      await m.createIndex(quoteItemsCompanyQuoteIdx);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(products);
        await m.createTable(quotes);
        await m.createTable(quoteItems);
        // SHOP-DBINDEX: v1 devices upgrading here create the tables fresh —
        // the indexes must ride along (same createTable gap as onCreate).
        await m.createIndex(productsCompanyIdx);
        await m.createIndex(quotesCompanyIdx);
        await m.createIndex(quoteItemsCompanyQuoteIdx);
      }
      // v2 devices hold the old `image` column; fresh v1→v4 creates the
      // new schema directly. Rename is safe only coming from v2.
      if (from == 2) {
        await customStatement(
          'ALTER TABLE products RENAME COLUMN image TO image_path',
        );
        await m.addColumn(products, products.description);
        await m.addColumn(products, products.minQty);
        await m.addColumn(products, products.qtyMultiple);
        await m.addColumn(products, products.isNew);
        await m.addColumn(products, products.sourceUrl);
      }
      // v3 predates the id tie-breaker on the pull cursor. Without it the
      // engine cannot page past a tied `updated_at` group.
      if (from < 4) {
        await m.addColumn(syncMeta, syncMeta.lastPullId);
      }
      // S-15 G1: the draft table is a pure addition — every other table's
      // rows survive byte-identical; nothing pre-existing is rewritten.
      // T2b: a device that ALREADY has the table (v5/v6) gets the note
      // column added; a v4 device gets the table created fresh (note
      // included) — else-if, never both.
      if (from < 5) {
        await m.createTable(cartDraft);
      } else if (from < 7) {
        await m.addColumn(cartDraft, cartDraft.note);
      }
      // T2a: nullable note per quote line — pure addition, no rewrites.
      // Guarded `from >= 2`: a v1 device freshly CREATES quote_items above
      // (current def already includes `note`) — unguarded addColumn would
      // double-add and crash the upgrade (PM fix 2026-10-02).
      if (from >= 2 && from < 6) {
        await m.addColumn(quoteItems, quoteItems.note);
      }
      // B10-1 (v8): nullable customer identity on quotes — same guarded
      // shape as the note column (a fresh v1 device creates the current
      // def including both columns).
      if (from >= 2 && from < 8) {
        await m.addColumn(quotes, quotes.customerName);
        await m.addColumn(quotes, quotes.customerPhone);
      }
      // B11-1 (v9): quote-level draft table — pure addition (like cartDraft
      // at v5); every pre-existing row survives byte-identical.
      if (from < 9) {
        await m.createTable(quoteDraft);
      }
      // B11-6 (v10): nullable delivery texts on quotes — the update_quote
      // pull mirrors them back (absent-safe applier). Same guarded shape as
      // the v8 customer columns (fresh v1 creates the current def).
      if (from >= 2 && from < 10) {
        await m.addColumn(quotes, quotes.deliveryAddress);
        await m.addColumn(quotes, quotes.deliverySlot);
      }
      // SHOP-DBINDEX-2 (v11): index backfill for EXISTING installs. Any
      // device whose db was ALREADY >= v2 upgrades vN -> v11 without ever
      // hitting the `from < 2` arm — it holds NONE of the 4 indexes (full
      // scans on every shelf/history/tenant query). All 4 creations here
      // are idempotent: the 3 shop-local ones are gated on a sqlite_master
      // probe (see _createIndexIfAbsent — a v1 device already created them
      // in the `from < 2` arm above), and the sync index's own SQL carries
      // `IF NOT EXISTS` (see syncOutboxPushIdx).
      if (from < 11) {
        await _createIndexIfAbsent(m, productsCompanyIdx);
        await _createIndexIfAbsent(m, quotesCompanyIdx);
        await _createIndexIfAbsent(m, quoteItemsCompanyQuoteIdx);
        await m.createIndex(syncOutboxPushIdx);
      }
    },
  );

  /// SHOP-DBINDEX-2 idempotency guard: drift 2.35.1 offers no
  /// create-if-absent API — `Migrator.createIndex` executes the Index's
  /// stored SQL verbatim (migration.dart:412 → entities.dart:63 keeps
  /// `createStatementsByDialect` as given) and the codegen emits plain
  /// `CREATE INDEX`, so re-creating an existing name throws. Each gated
  /// creation probes sqlite_master first (the same authority SQLite's
  /// `CREATE INDEX IF NOT EXISTS` reads) — keeping the codegen Index
  /// instances as the single DDL source with no hand-written duplication.
  Future<void> _createIndexIfAbsent(Migrator m, Index index) async {
    final existing = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'index' AND name = ?",
      variables: [Variable.withString(index.entityName)],
    ).get();
    if (existing.isEmpty) {
      await m.createIndex(index);
    }
  }
}
