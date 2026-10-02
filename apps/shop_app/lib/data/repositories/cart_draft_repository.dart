import 'package:shop_app/data/database/app_database.dart';

/// S-15 G1 (TASK CART-DRAFT) — persistence seam for the unsubmitted draft
/// cart. Deliberately NOT the quotes tables (PM P1): a lightweight
/// device-local `cart_draft(code, qty)` table that survives process death.
/// No user scoping — the draft survives logout (PM P5); the binary IS the
/// tenant. Lives in its own file so the cart feature depends on this seam,
/// never on Drift details.
abstract class CartDraftStore {
  /// Persisted (code, qty) pairs, insertion order.
  Future<List<({String code, int qty})>> load();

  /// Atomically replaces the whole draft with [rows] (delete-all + re-insert
  /// in one transaction) — the debounced save always writes the FULL current
  /// cart, so there is no per-line merge logic to get wrong.
  Future<void> replaceAll(List<({String code, int qty})> rows);

  /// Deletes every draft row. Used ONLY on the post-submit-success clear
  /// path — immediate, never debounced, so a crash after submit can never
  /// resurrect a submitted cart.
  Future<void> clear();
}

class DriftCartDraftStore implements CartDraftStore {
  final AppDatabase db;
  DriftCartDraftStore(this.db);

  @override
  Future<List<({String code, int qty})>> load() async {
    final rows = await db.select(db.cartDraft).get();
    return [for (final r in rows) (code: r.code, qty: r.qty)];
  }

  @override
  Future<void> replaceAll(List<({String code, int qty})> rows) {
    return db.transaction(() async {
      await db.delete(db.cartDraft).go();
      if (rows.isEmpty) return;
      await db.batch(
        (b) => b.insertAll(db.cartDraft, [
          for (final r in rows)
            CartDraftCompanion.insert(code: r.code, qty: r.qty),
        ]),
      );
    });
  }

  @override
  Future<void> clear() => db.delete(db.cartDraft).go();
}
