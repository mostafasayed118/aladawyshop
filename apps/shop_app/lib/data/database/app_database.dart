import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'shop_tables.dart';

part 'app_database.g.dart';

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
  @override
  int get schemaVersion => 10;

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
      // the shop tables below), so the index is created explicitly. DDL is
      // duplicated verbatim from core's sync_db.g.dart — a future core
      // alignment task should expose a standalone instance to import.
      await m.createIndex(
        Index(
          'sync_outbox_push_idx',
          'CREATE INDEX sync_outbox_push_idx ON sync_outbox (company_id, status, created_at)',
        ),
      );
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
    },
  );
}
