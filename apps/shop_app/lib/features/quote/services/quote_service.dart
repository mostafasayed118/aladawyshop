import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/services/cart_line.dart';
import 'package:shop_app/shared/data/pricing.dart';

/// Soft-deleted rows block the whole submit  the cart is retained and the
/// page names [codes] via `str.quoteBlockedDeleted`.
class QuoteSoftDeletedException implements Exception {
  final List<String> codes;
  const QuoteSoftDeletedException(this.codes);
  @override
  String toString() => 'QuoteSoftDeletedException: ${codes.join(', ')}';
}

/// Vanished codes (no products row) are auto-stripped by the page  no submit,
/// the message names the stripped [codes] via `str.quoteStrippedVanished`.
class QuoteVanishedException implements Exception {
  final List<String> codes;
  const QuoteVanishedException(this.codes);
  @override
  String toString() => 'QuoteVanishedException: ${codes.join(', ')}';
}

/// One floor violation: cart qty vs the fresh row's order floor.
class QuoteFloorViolation {
  final String code;
  final int qty;
  final int minQty;
  final int qtyMultiple;
  const QuoteFloorViolation({
    required this.code,
    required this.qty,
    required this.minQty,
    required this.qtyMultiple,
  });
}

/// minQty/qtyMultiple floors block the whole submit  the page names each
/// code + required qty via `str.quoteFloor`. Stepper UI is unchanged.
class QuoteFloorException implements Exception {
  final List<QuoteFloorViolation> violations;
  const QuoteFloorException(this.violations);
  @override
  String toString() =>
      'QuoteFloorException: ${violations.map((v) => v.code).join(', ')}';
}

/// SHOP-CLOSE-LOOP: the server caps BOTH delivery texts at 280 chars
/// (per-row FINAL `invalid_delivery`)  the same caps are mirrored
/// client-side, so an oversized draft never leaves the device.
enum QuoteDeliveryField { address, slot }

/// Which delivery field(s) broke the 280 cap  the page names each via
/// `str.deliveryTooLong(<field label>)`. Blocks the whole submit, zero
/// writes (same guard style as vanish/soft-delete/floor).
class QuoteDeliveryException implements Exception {
  final List<QuoteDeliveryField> fields;
  const QuoteDeliveryException(this.fields);
  @override
  String toString() =>
      'QuoteDeliveryException: ${fields.map((f) => f.name).join(', ')}';
}

/// The server-side cap for `delivery_address` / `delivery_slot` (string
/// <=280 else FINAL)  mirrored here and used as the entry `maxLength`.
const int maxDeliveryFieldLength = 280;

/// Resolved submit line  the FRESH products row + the cart qty (+ note).
class _FreshLine {
  final Product product;
  final int qty;

  /// T2a per-line note  carried through the local item row AND the payload
  /// (always-emit key, null when empty  MNT-09 contract).
  final String? note;

  /// E4-PERLINE: the line's RESOLVED tier  the stamp wins, the quote
  /// default fills an unstamped line; the wire key is ALWAYS a concrete
  /// 'retail'|'wholesale' (B4) and the line prices at ITS tier.
  final QuoteTier tier;
  const _FreshLine({
    required this.product,
    required this.qty,
    required this.tier,
    this.note,
  });

  /// The line's own pricing strategy (the resolved tier's), used for the
  /// payload price + the local snapshot  the global strategy no longer
  /// decides a stamped line's money (B3).
  PriceStrategy get strategy =>
      tier == QuoteTier.wholesale ? WholesaleStrategy() : RetailStrategy();
}

/// Quote submission  **عرض سعر بدون دفع** (like aladawyshop.com).
///
/// One atomic Drift transaction: `quotes` row + `quote_items` rows + one
/// `sync_outbox` row. All three writers share the single [AppDatabase]
/// connection from the composition root (injection registers it as both
/// [AppDatabase] and [SyncSchemaDb]), so a mid-transaction failure rolls
/// back everything  no orphan rows, ever.
///
/// CART-SUBMIT (S-15): the money path is FRESH  totals, `priceSnapshot` and
/// the outbox payload all come from the current products rows, never from the
/// CartLine snapshots (the on-screen cart may go stale while the app stays
/// open across a pull  accepted, display-only). Guards run BEFORE the
/// transaction with zero writes: vanished codes throw [QuoteVanishedException]
/// (page strips, no submit), soft-deleted rows throw
/// [QuoteSoftDeletedException] (whole submit blocked), floor violations throw
/// [QuoteFloorException].
class QuoteService {
  final QuoteRepository quotes;
  final QuoteItemRepository items;
  final ProductRepository products;
  final OutboxService outbox;
  final CompanyConfig company;

  /// Resolves the signed-in auth uid for owner attribution (TASK QUOTES-PULL,
  /// `ShopAuthUid`). Null = demo/offline gate  the server writes user_id
  /// NULL-tolerantly (push_create_quote, 20261004000000_quotes_owner.sql).
  final Future<String?> Function()? resolveUid;
  final String Function() _newId;

  QuoteService({
    required this.quotes,
    required this.items,
    required this.products,
    required this.outbox,
    required this.company,
    this.resolveUid,
    String Function()? newId,
  }) : _newId = newId ?? const Uuid().v4;

  /// Submits the cart. [quoteId] is injectable for idempotent retry
  /// (same id → same outbox entity); defaults to uuid v4. Callers that retry
  /// a user-visible send (quote_page `_send`) pass a STABLE id across retries
  /// until success  a new id is minted only after a successful submit.
  ///
  /// SHOP-CLOSE-LOOP: [couponCode] / [deliveryAddress] / [deliverySlot] are
  /// the cart's applied coupon code + delivery draft  quote-level keys the
  /// server accepts (v14). All three are ALWAYS emitted (JSON null when
  /// absent  same always-emit rationale as the per-line note key: the TS
  /// validator + SQL writer only ever see one payload shape). The discount
  /// itself is computed SERVER-side (`least(coupon.amount, chosen-tier
  /// gross)`); the client sends only the code, never an amount.
  Future<String> submitQuote({
    required List<CartLine> lines,
    required bool wholesale,
    String? couponCode,
    String? deliveryAddress,
    String? deliverySlot,

    /// B10-1: optional customer identity  quote-level keys the server
    /// accepts (v15). ALWAYS emitted (JSON null when absent  same
    /// always-emit rationale as the other optional keys: MNT-09 key-set).
    /// Trimmed here; the 280-char server cap is mirrored below.
    String? customerName,
    String? customerPhone,
    String? quoteId,
  }) async {
    if (lines.isEmpty) throw ArgumentError('quote is empty');
    for (final l in lines) {
      if (l.qty <= 0) {
        throw ArgumentError('qty must be positive: ${l.product.code}');
      }
      // The 280 note cap is enforced at CONSTRUCTION (CartLine's body,
      // release-safe)  an oversized note can never reach this service.
    }

    // Resolve every line against the FRESH products row (money path).
    // SYNC-PERF: ONE scoped set-query for the whole cart (was: one
    // `byCode` query per line)  the map collapses duplicate codes to the
    // same row, and the guards below iterate `lines` in the SAME order,
    // so the exception shape/order is unchanged.
    final vanished = <String>[];
    final softDeleted = <String>[];
    final floors = <QuoteFloorViolation>[];
    final fresh = <_FreshLine>[];
    final rows = await products.byCodes([
      for (final l in lines) l.product.code,
    ]);
    final byCode = {for (final p in rows) p.code: p};
    for (final l in lines) {
      final row = byCode[l.product.code];
      if (row == null) {
        if (!vanished.contains(l.product.code)) vanished.add(l.product.code);
        continue;
      }
      if (row.deletedAt != null) {
        if (!softDeleted.contains(row.code)) softDeleted.add(row.code);
        continue;
      }
      if (l.qty < row.minQty ||
          (row.qtyMultiple > 0 && l.qty % row.qtyMultiple != 0)) {
        floors.add(
          QuoteFloorViolation(
            code: row.code,
            qty: l.qty,
            minQty: row.minQty,
            qtyMultiple: row.qtyMultiple,
          ),
        );
        continue;
      }
      fresh.add(
        _FreshLine(
          product: row,
          qty: l.qty,
          note: l.note,
          // E4-PERLINE: the line's STAMP wins; the quote default fills an
          // unstamped line (legacy rows behave exactly as before).
          tier: l.tier ?? (wholesale ? QuoteTier.wholesale : QuoteTier.retail),
        ),
      );
    }

    // Guard order: vanished strips first (page removes them, keeps the rest);
    // the next attempt then surfaces soft-delete / floor / delivery blocks
    // on survivors.
    if (vanished.isNotEmpty) throw QuoteVanishedException(vanished);
    if (softDeleted.isNotEmpty) throw QuoteSoftDeletedException(softDeleted);
    if (floors.isNotEmpty) throw QuoteFloorException(floors);
    // SHOP-CLOSE-LOOP: mirror the server's 280-char delivery caps  reject
    // (block the whole submit naming the field), zero writes, before the
    // transaction (same guard style as vanish/soft-delete/floor).
    final tooLong = <QuoteDeliveryField>[
      if (deliveryAddress != null &&
          deliveryAddress.length > maxDeliveryFieldLength)
        QuoteDeliveryField.address,
      if (deliverySlot != null && deliverySlot.length > maxDeliveryFieldLength)
        QuoteDeliveryField.slot,
    ];
    if (tooLong.isNotEmpty) throw QuoteDeliveryException(tooLong);
    // B10-1: mirror the server's 280-char customer caps  same guard
    // family (blocks the whole submit, zero writes).
    final custName = customerName?.trim(), custPhone = customerPhone?.trim();
    if ((custName?.length ?? 0) > maxDeliveryFieldLength ||
        (custPhone?.length ?? 0) > maxDeliveryFieldLength) {
      throw ArgumentError('customer field exceeds 280 chars');
    }

    final id = quoteId ?? _newId();
    final uid = await resolveUid?.call();
    final now = DateTime.now().millisecondsSinceEpoch;
    double retail = 0, whole = 0;
    for (final f in fresh) {
      retail += f.product.retailPrice * f.qty;
      whole += (f.product.wholesalePrice ?? f.product.retailPrice) * f.qty;
    }
    final total = wholesale ? whole : retail;

    final payload = jsonEncode({
      'type': 'create_quote', // server routes by this (push_outbox_batch)
      'quote_id': id,
      'company_id': company.companyId,
      // QUOTES-PULL: owner attribution  the signed-in auth uid; null keeps
      // the legacy ownerless row (server is NULL-tolerant).
      'user_id': uid,
      'tier': wholesale ? 'wholesale' : 'retail',
      'total': total,
      // SHOP-CLOSE-LOOP: the three quote-level OPTIONAL keys are ALWAYS
      // emitted (null when absent  same rationale as the line note key, so
      // the MNT-09 key-set stays stable). `coupon` is the registry CODE
      // (server validates + computes the discount); the delivery texts are
      // stored verbatim (<=280 chars, guarded above). No `delivery_fee` —
      // the server owns the fee and never accepts it from the payload.
      'coupon': couponCode,
      'delivery_address': deliveryAddress,
      'delivery_slot': deliverySlot,
      // B10-1: customer identity  always emitted, null when absent.
      'customer_name': custName,
      'customer_phone': custPhone,
      'lines': [
        // T2a: the note key is ALWAYS emitted per line (null when empty) —
        // the MNT-09 key-set stays stable across note/no-note carts, so the
        // TS validator + SQL writer only ever see one line shape.
        // E4-PERLINE (v17): `tier` joins the always-emit key-set with a
        // CONCRETE value (B4)  the line's resolved snapshot tier.
        for (final f in fresh)
          {
            'code': f.product.code,
            'qty': f.qty,
            'price': f.strategy.price(f.product),
            'note': f.note,
            'tier': f.tier.wireName,
          },
      ],
    });

    await quotes.db.transaction(() async {
      await quotes.db
          .into(quotes.db.quotes)
          .insert(
            QuotesCompanion.insert(
              id: id,
              companyId: company.companyId,
              status: const Value('sent'),
              totalRetail: Value(retail),
              totalWholesale: Value(whole),
              // QUOTES-TIER (v17): the quote-level tier stamp  the SAME
              // wire value the payload carries above, so the local row and
              // the server row agree from birth (no inference needed).
              tier: Value(wholesale ? 'wholesale' : 'retail'),
              // B10-1: customer identity persists locally too.
              customerName: Value(custName),
              customerPhone: Value(custPhone),
              createdAt: now,
            ),
          );
      // SYNC-PERF: all item rows in ONE drift batch  a batch commits with
      // the enclosing transaction, so the atomicity contract is unchanged
      // (quotes insert + outbox.enqueue stay exactly as they were).
      await quotes.db.batch((b) {
        for (final f in fresh) {
          b.insert(
            items.db.quoteItems,
            QuoteItemsCompanion.insert(
              id: _newId(),
              companyId: company.companyId,
              quoteId: id,
              productId: f.product.id,
              qty: Value(f.qty),
              priceSnapshot: f.strategy.price(f.product),
              // T2a: the receipt PDF re-renders from THIS row.
              note: Value(f.note),
              // E4-PERLINE: the line's resolved tier persists locally too
              // (the mixed receipt reads it; legacy rows stay NULL).
              tier: Value(f.tier.wireName),
            ),
          );
        }
      });
      await outbox.enqueue(
        entityType: 'quote',
        entityId: id,
        operation: SyncOperation.create,
        payloadJson: payload,
      );
    });
    return id;
  }

  /// B11-6: quote-level EDIT  customer identity + delivery texts ONLY.
  /// Contract v16 (push_outbox_batch) + server `push_update_quote`
  /// (20261006000011): lines/totals/coupon are NOT writable on update —
  /// the server leaves quote_items + the money columns untouched. The edit
  /// is accepted server-side ONLY while `status='sent'` and no coupon is
  /// attached; anything else answers the FINAL verdict
  /// `quote_not_editable` (the outbox row parks terminally  the UI only
  /// exposes the edit on synced, still-'sent' receipts, so this is a
  /// backstop, not a UX path).
  ///
  /// Local write (same single-transaction shape as submit): the quotes row
  /// gets the new values immediately (optimistic) + ONE outbox row
  /// ([SyncOperation.update], type `update_quote`). The receipt's sync
  /// badge re-derives from the NEWEST outbox row for the quote.
  Future<void> updateQuote({
    required String quoteId,
    String? customerName,
    String? customerPhone,
    String? deliveryAddress,
    String? deliverySlot,
  }) async {
    final custName = customerName?.trim(), custPhone = customerPhone?.trim();
    // Mirror the server's 280-char caps  zero writes when violated.
    if ((custName?.length ?? 0) > maxDeliveryFieldLength ||
        (custPhone?.length ?? 0) > maxDeliveryFieldLength ||
        (deliveryAddress?.length ?? 0) > maxDeliveryFieldLength ||
        (deliverySlot?.length ?? 0) > maxDeliveryFieldLength) {
      throw ArgumentError('field exceeds 280 chars');
    }

    final uid = await resolveUid?.call();
    final payload = jsonEncode({
      // MNT-09 key-set: the four optional text keys are ALWAYS emitted
      // (JSON null when absent)  the server's jsonb-null cure treats
      // absent and null alike (both clear the column).
      'type': 'update_quote',
      'quote_id': quoteId,
      'company_id': company.companyId,
      'user_id': uid,
      'customer_name': custName,
      'customer_phone': custPhone,
      'delivery_address': deliveryAddress,
      'delivery_slot': deliverySlot,
    });

    await quotes.db.transaction(() async {
      await (quotes.db.update(quotes.db.quotes)..where(
            (t) => t.id.equals(quoteId) & t.companyId.equals(company.companyId),
          ))
          .write(
            QuotesCompanion(
              customerName: Value(custName),
              customerPhone: Value(custPhone),
              deliveryAddress: Value(deliveryAddress),
              deliverySlot: Value(deliverySlot),
            ),
          );
      await outbox.enqueue(
        entityType: 'quote',
        entityId: quoteId,
        operation: SyncOperation.update,
        payloadJson: payload,
      );
    });
  }
}
