import 'package:drift/drift.dart' show Value;

import 'package:shop_app/data/database/app_database.dart';

/// S-15 G1 (TASK CART-DRAFT)  persistence seam for the unsubmitted draft
/// cart. Deliberately NOT the quotes tables (PM P1): a lightweight
/// device-local `cart_draft(code, qty)` table that survives process death.
/// No user scoping  the draft survives logout (PM P5); the binary IS the
/// tenant. Lives in its own file so the cart feature depends on this seam,
/// never on Drift details.
/// T2b: rows carry the optional per-line [note] too (null = none).
/// E4-PERLINE: rows carry the optional per-line [tier] wire string as well
/// (null = unstamped).
abstract class CartDraftStore {
  /// Persisted (code, qty, note, tier) rows, insertion order.
  Future<List<({String code, int qty, String? note, String? tier})>> load();

  /// Atomically replaces the whole draft with [rows] (delete-all + re-insert
  /// in one transaction)  the debounced save always writes the FULL current
  /// cart, so there is no per-line merge logic to get wrong.
  Future<void> replaceAll(
    List<({String code, int qty, String? note, String? tier})> rows,
  );

  /// B11-1: the quote-LEVEL draft (single row): coupon CODE + delivery texts
  /// + customer identity. Null = field unset; the row itself may not exist.
  Future<QuoteLevelDraft?> loadQuote();

  /// Upserts the quote-level draft (single row, id pinned to 1)  full
  /// snapshot semantics like [replaceAll]: the debounced save always writes
  /// the FULL current quote fields, no per-field merge to get wrong.
  Future<void> saveQuote(QuoteLevelDraft data);

  /// Deletes every draft row (line rows AND the quote-level row). Used ONLY
  /// on the post-submit-success clear path  immediate, never debounced, so
  /// a crash after submit can never resurrect a submitted cart.
  Future<void> clear();
}

/// B11-1: quote-level draft snapshot. Coupon rides as its CODE (restore
/// re-resolves against the server catalog  the server owns coupon truth).
typedef QuoteLevelDraft = ({
  String? couponCode,
  String? deliveryAddress,
  String? deliverySlotNote,
  String? customerName,
  String? customerPhone,
});

class DriftCartDraftStore implements CartDraftStore {
  final AppDatabase db;
  DriftCartDraftStore(this.db);

  @override
  Future<List<({String code, int qty, String? note, String? tier})>>
  load() async {
    final rows = await db.select(db.cartDraft).get();
    return [
      for (final r in rows)
        (code: r.code, qty: r.qty, note: r.note, tier: r.tier),
    ];
  }

  @override
  Future<void> replaceAll(
    List<({String code, int qty, String? note, String? tier})> rows,
  ) {
    return db.transaction(() async {
      await db.delete(db.cartDraft).go();
      if (rows.isEmpty) return;
      await db.batch(
        (b) => b.insertAll(db.cartDraft, [
          for (final r in rows)
            CartDraftCompanion.insert(
              code: r.code,
              qty: r.qty,
              note: Value(r.note),
              tier: Value(r.tier),
            ),
        ]),
      );
    });
  }

  @override
  Future<void> clear() async {
    await db.delete(db.cartDraft).go();
    await db.delete(db.quoteDraft).go();
  }

  /// EXEMPTION (multitenancy.md §5): the quote draft is ONE device-local
  /// row (id == 1), not tenant business data  no company_id filter applies.
  @override
  Future<QuoteLevelDraft?> loadQuote() async {
    final query = db.select(db.quoteDraft)..where((t) => t.id.equals(1));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return (
      couponCode: row.couponCode,
      deliveryAddress: row.deliveryAddress,
      deliverySlotNote: row.deliverySlotNote,
      customerName: row.customerName,
      customerPhone: row.customerPhone,
    );
  }

  @override
  Future<void> saveQuote(QuoteLevelDraft data) {
    return db
        .into(db.quoteDraft)
        .insertOnConflictUpdate(
          QuoteDraftCompanion.insert(
            id: const Value(1),
            couponCode: Value(data.couponCode),
            deliveryAddress: Value(data.deliveryAddress),
            deliverySlotNote: Value(data.deliverySlotNote),
            customerName: Value(data.customerName),
            customerPhone: Value(data.customerPhone),
          ),
        );
  }
}
