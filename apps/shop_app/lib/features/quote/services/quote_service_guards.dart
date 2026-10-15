part of 'quote_service.dart';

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
