import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';

import 'shop_tables.dart';

part 'app_database.g.dart';

/// TINT-CODE (v12): the SINGLE source of truth mapping the seeded Arabic
/// family names to stable category codes. Consumed by BOTH the v12 upgrade
/// arm (CASE backfill below) and the fresh-install seed insert (seed.dart
/// reads it directly  ONE mechanism, no duplicated literals). Names not
/// listed (unknown/future categories) map to nothing: those rows stay NULL.
const Map<String, String> productCategoryCodeByName = {
  'مستلزمات المائدة': 'tableware',
  'أكياس وتغليف': 'bags_wrap',
  'فويل وورق': 'foil_paper',
  'لواصق': 'adhesives',
  'أدوات المطبخ': 'kitchen_tools',
  'العناية بالمنزل': 'home_care',
};

/// W3-DATA (website parity): app category_code → aladawyshop.com category
/// slug (handoff catalog.json `categories[].slug`, same 6 families in the
/// same order). A code map  NOT per-row slug copies  so the seed stays in
/// app terms and a future slug rename edits ONE line. Loader-validated:
/// every seeded row's category_code must resolve (fail-loud on drift).
const Map<String, String> websiteCategorySlugByAppCode = {
  'tableware': 'disposables',
  'bags_wrap': 'bags',
  'foil_paper': 'foil-paper',
  'adhesives': 'tapes',
  'kitchen_tools': 'kitchen',
  'home_care': 'home-care',
};

/// W3-DATA (website parity): the seeded Arabic unit → aladawyshop.com unit
/// key (handoff README §11: piece قطعة · pack باكو · kg كيلو · roll رول ·
/// metre متر · set طقم). `متر`/metre is listed for completeness  the real
/// shelf carries none (the unit-distribution test pins 0). Loader-validated
/// like the category map.
const Map<String, String> websiteUnitKeyByArabicUnit = {
  'قطعة': 'piece',
  'باكو': 'pack',
  'كيلو': 'kg',
  'رول': 'roll',
  'متر': 'metre',
  'طقم': 'set',
};

/// CORE-ALIGNMENT: the sync index definition is single-sourced in core now
/// (adawy_core's standalone `syncOutboxPushIdx`  importable by any
/// SyncSchemaDb implementor, unlike the codegen's late-final instance). Its
/// SQL carries `IF NOT EXISTS`, so the v11 backfill arm below stays safe on
/// devices that already created the index via onCreate.

/// ONE database for shop_app: sync schema (from core) + domain tables on a
/// single connection  quote + outbox commit in one transaction (T9), and
/// PullEngine's cursor advances in the same tx as the domain apply.
///
/// Wiring: `extends _$AppDatabase` (domain codegen) + `implements
/// SyncSchemaDb` (core's narrow sync contract  see its doc for why plain
/// `extends SyncDb` is impossible). The sync table implementations are
/// core's own (`$SyncOutboxTable(this)`), so DDL stays single-sourced.
@DriftDatabase(
  tables: [Products, Quotes, QuoteItems, CartDraft, QuoteDraft, Notifications],
)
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
  ///      + `quotes.customer_phone`  pure addition, no rewrites.
  /// v9 = quote-level draft (B11-1): additive single-row `quote_draft`
  ///      (coupon code + delivery texts + customer identity)  pure addition.
  /// v10 (B11-6): nullable `delivery_address`/`delivery_slot` on quotes —
  ///      the server-side edit (update_quote) writes them and the pull
  ///      mirrors them back; nullable, old rows stay null. Pure addition.
  /// v11 (SHOP-DBINDEX-2): NO schema change  backfills the 4 indexes for
  ///      installs that upgraded past the `from < 2` arm (every install
  ///      predating SHOP-DBINDEX reached v10 with NONE of them).
  /// v12 (TINT-CODE): additive nullable `products.category_code`  the
  ///      stable non-text tint key. Backfilled from the seeded Arabic names
  ///      via the single [productCategoryCodeByName] map (shared with the
  ///      fresh-install seed); unknown names stay NULL.
  /// v13 (audit 2026-10-05): NO schema change  three additive composite
  ///      pull indexes (company+serverId on products/quotes,
  ///      company+createdAt on quotes) for the batched pull lookups.
  /// v14 (NOTIF N-DATA): additive `notifications` cache table (mirror of
  ///      public.notifications) + its (user_id, created_at) index  pure
  ///      addition, no rewrites.
  /// v15 (W3-DATA): additive nullable `products.options_json`  the website
  ///      product options (colour/size/scent, price-independent) as JSON
  ///      TEXT (mirrors notifications.payload encoding). Pure addition, no
  ///      backfill (pre-existing rows stay NULL).
  /// v16 (E4-PERLINE): additive nullable `quote_items.tier` +
  ///      `cart_draft.tier`  the line's resolved tier snapshot ('retail'|
  ///      'wholesale', mirrors server 20261012090000). Pure addition, no
  ///      backfill (legacy rows stay NULL = inferred).
  /// v17 (QUOTES-TIER): additive nullable `quotes.tier`  the quote-level
  ///      tier mirror of server `quotes.tier` (TIER-BRIDGE 2026-10-07). Pure
  ///      addition, no backfill (NULL = legacy/both-totals row  inferred).
  /// v18 (PERF, audit 2026-11-06): additive `sync_outbox_entity_idx`
  ///      (company_id, entity_type, entity_id)  the entity-scoped outbox
  ///      probes had no covering index (core SyncDb v4 carries the same
  ///      definition). Pure index addition; its SQL is IF NOT EXISTS, so
  ///      re-running the arm on a db that already has it is a no-op.
  @override
  int get schemaVersion => 18;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(syncOutbox);
      await m.createTable(syncMeta);
      // SHOP-DIP-2 (CORE-DBINDEX fallback): createTable does NOT create
      // @TableIndex indexes (same gap SHOP-DBINDEX closed for the shop
      // tables below), so the sync indexes are created explicitly from the
      // core single-sourced definitions (also used by the upgrade arms).
      await m.createIndex(syncOutboxPushIdx);
      await m.createIndex(syncOutboxEntityIdx);
      await m.createTable(products);
      await m.createTable(quotes);
      await m.createTable(quoteItems);
      await m.createTable(cartDraft);
      await m.createTable(quoteDraft);
      // NOTIF N-DATA (v14): the notifications cache mirror + its index (same
      // createTable gap as every @TableIndex above).
      await m.createTable(notifications);
      await m.createIndex(notificationsUserCreatedIdx);
      // SHOP-DBINDEX (GROUP-HARDEN G2): the migrator's createTable does NOT
      // create @TableIndex-declared indexes (verified in drift's
      // migration.dart)  fresh installs silently lacked ALL of them. Every
      // declared index is created explicitly here and in the v2 upgrade arm
      // below (the only other place these tables are created fresh).
      await m.createIndex(productsCompanyIdx);
      await m.createIndex(quotesCompanyIdx);
      await m.createIndex(quoteItemsCompanyQuoteIdx);
      // audit 2026-10-05 (v13): composite pull indexes  same createTable
      // gap as above, so fresh installs create them explicitly too.
      await m.createIndex(productsCompanyServerIdx);
      await m.createIndex(quotesCompanyServerIdx);
      await m.createIndex(quotesCompanyCreatedIdx);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(products);
        await m.createTable(quotes);
        await m.createTable(quoteItems);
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
      // S-15 G1: the draft table is a pure addition  every other table's
      // rows survive byte-identical; nothing pre-existing is rewritten.
      // T2b: a device that ALREADY has the table (v5/v6) gets the note
      // column added; a v4 device gets the table created fresh (note
      // included)  else-if, never both.
      if (from < 5) {
        await m.createTable(cartDraft);
      } else if (from < 7) {
        await m.addColumn(cartDraft, cartDraft.note);
      }
      // T2a: nullable note per quote line  pure addition, no rewrites.
      // Guarded `from >= 2`: a v1 device freshly CREATES quote_items above
      // (current def already includes `note`)  unguarded addColumn would
      // double-add and crash the upgrade (PM fix 2026-10-02).
      if (from >= 2 && from < 6) {
        await m.addColumn(quoteItems, quoteItems.note);
      }
      // B10-1 (v8): nullable customer identity on quotes  same guarded
      // shape as the note column (a fresh v1 device creates the current
      // def including both columns).
      if (from >= 2 && from < 8) {
        await m.addColumn(quotes, quotes.customerName);
        await m.addColumn(quotes, quotes.customerPhone);
      }
      // B11-1 (v9): quote-level draft table  pure addition (like cartDraft
      // at v5); every pre-existing row survives byte-identical.
      if (from < 9) {
        await m.createTable(quoteDraft);
      }
      // B11-6 (v10): nullable delivery texts on quotes  the update_quote
      // pull mirrors them back (absent-safe applier). Same guarded shape as
      // the v8 customer columns (fresh v1 creates the current def).
      if (from >= 2 && from < 10) {
        await m.addColumn(quotes, quotes.deliveryAddress);
        await m.addColumn(quotes, quotes.deliverySlot);
      }
      // SHOP-DBINDEX-2 (v11): index backfill for EXISTING installs. Any
      // device whose db was ALREADY >= v2 upgrades vN -> v11 without ever
      // hitting the `from < 2` arm  it holds NONE of the 4 indexes (full
      // scans on every shelf/history/tenant query). All 4 creations here
      // are idempotent: the 3 shop-local ones are gated on a sqlite_master
      // probe (see _createIndexIfAbsent  a v1 device already created them
      // in the `from < 2` arm above), and the sync index's own SQL carries
      // `IF NOT EXISTS` (see syncOutboxPushIdx).
      if (from < 11) {
        await _createIndexIfAbsent(m, productsCompanyIdx);
        await _createIndexIfAbsent(m, quotesCompanyIdx);
        await _createIndexIfAbsent(m, quoteItemsCompanyQuoteIdx);
        await m.createIndex(syncOutboxPushIdx);
      }
      // TINT-CODE (v12): the card tint ladder used to key off the seeded
      // ARABIC category names (data-as-key coupling  a renamed category
      // silently lost its tint). Additive nullable `products.category_code`,
      // backfilled via ONE CASE statement built from the single
      // productCategoryCodeByName map above (the same const the
      // fresh-install seed inserts from). Guarded `from >= 2` (same shape
      // as the v6/v8/v10 addColumn arms): a v1 device freshly CREATES
      // products above with the current def (column included)  an
      // unguarded add would die on duplicate-column. Unknown names →
      // NULL (never invent codes); the pull applier doesn't write the
      // column, so pulled rows stay NULL by design.
      if (from >= 2 && from < 12) {
        await m.addColumn(products, products.categoryCode);
        await customStatement(
          'UPDATE products SET category_code = CASE category '
          '${productCategoryCodeByName.keys.map((_) => 'WHEN ? THEN ?').join(' ')} '
          'ELSE NULL END',
          [
            // customStatement binds RAW values (unlike customSelect's
            // Variable wrapper)  strings straight to sqlite3.
            for (final entry in productCategoryCodeByName.entries) ...[
              entry.key,
              entry.value,
            ],
          ],
        );
      }
      // audit 2026-10-05 (v13): composite pull indexes for EXISTING
      // installs  idempotent via the same _createIndexIfAbsent probe as
      // the v11 arm (fresh installs created them in onCreate above).
      if (from < 13) {
        await _createIndexIfAbsent(m, productsCompanyServerIdx);
        await _createIndexIfAbsent(m, quotesCompanyServerIdx);
        await _createIndexIfAbsent(m, quotesCompanyCreatedIdx);
      }
      // NOTIF N-DATA (v14): the notifications cache table  pure addition
      // (like cartDraft at v5 / quoteDraft at v9); every pre-existing row
      // survives byte-identical. The user+created index rides along (same
      // createTable gap as onCreate).
      if (from < 14) {
        await m.createTable(notifications);
        await m.createIndex(notificationsUserCreatedIdx);
      }
      // W3-DATA (v15): product options as JSON TEXT  additive nullable
      // column, no backfill (pre-existing rows keep NULL until the server
      // contract carries options). Guarded `from >= 2`: a v1 device
      // freshly CREATES products above with the current def (column
      // included)  same shape as the v6/v8/v10/v12 addColumn arms.
      if (from >= 2 && from < 15) {
        await m.addColumn(products, products.optionsJson);
      }
      // E4-PERLINE (v16): the per-line tier  additive nullable columns on
      // quote_items + cart_draft, no backfill (legacy rows stay NULL =
      // inferred). Both guarded `from >= table-create version`: a device
      // that freshly CREATES the table above gets the current def (column
      // included)  an unguarded add would die on duplicate-column (the
      // v6 note lesson). cart_draft rides the SAME guard shape (its
      // else-if chain above ends at the note add; this arm is separate  a
      // v5+ device holds the table and needs the column added).
      if (from >= 2 && from < 16) {
        await m.addColumn(quoteItems, quoteItems.tier);
      }
      if (from >= 5 && from < 16) {
        await m.addColumn(cartDraft, cartDraft.tier);
      }
      // QUOTES-TIER (v17): the quote-level tier  additive nullable column
      // mirroring server `quotes.tier` (TIER-BRIDGE 2026-10-07). Guarded
      // `from >= 2`: quotes is created fresh in the `from < 2` arm above
      // with the current def (column included)  an unguarded add would
      // die on duplicate-column (the v6 note lesson). No backfill: NULL =
      // inferred (the per-line snapshots + totals inference stay the
      // fallback).
      if (from >= 2 && from < 17) {
        await m.addColumn(quotes, quotes.tier);
      }
      // PERF (v18, audit 2026-11-06): entity-scoped outbox index. Its SQL
      // carries IF NOT EXISTS, so devices whose onCreate already created it
      // (fresh installs from this version) are safe to re-run through.
      if (from < 18) {
        await m.createIndex(syncOutboxEntityIdx);
      }
    },
  );

  /// SHOP-DBINDEX-2 idempotency guard: drift 2.35.1 offers no
  /// create-if-absent API  `Migrator.createIndex` executes the Index's
  /// stored SQL verbatim (migration.dart:412 → entities.dart:63 keeps
  /// `createStatementsByDialect` as given) and the codegen emits plain
  /// `CREATE INDEX`, so re-creating an existing name throws. Each gated
  /// creation probes sqlite_master first (the same authority SQLite's
  /// `CREATE INDEX IF NOT EXISTS` reads)  keeping the codegen Index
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
