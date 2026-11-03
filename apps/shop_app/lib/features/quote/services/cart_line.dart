import 'package:equatable/equatable.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// One cart line  the [Product] row is snapshotted at add-time, so the
/// submitted `price_snapshot` is the price the user saw. Tier switches
/// recompute from the snapshot's two prices (same result, no reload).
/// S-15: the snapshot is display-only now  restore re-resolves FRESH rows
/// and submit re-resolves fresh money (CART-SUBMIT), so a line held open
/// across a pull may briefly show a stale price (accepted, display-only).
///
/// SHOP-DIP (S1): moved verbatim from the presentation cubit into
/// services/ (P5  out of domain/, it imports the Drift row). The
/// cubit re-exports it for existing call sites.
class CartLine extends Equatable {
  /// Per-line free-text note cap (T2a). The server answers 422 FINAL for a
  /// longer note (push_outbox_batch `invalid_lines`), so the client enforces
  /// the cap BEFORE submit  the UI field (T2b) reads this for `maxLength`.
  static const maxNoteLength = 280;

  final Product product;
  final int qty;

  /// Optional per-line note  null = none (the payload key is ALWAYS emitted,
  /// null when empty: MNT-09 key-set stays stable). The cap is enforced HERE
  /// (not an assert  release-safe too): the server answers 422 FINAL for a
  /// longer note, so an oversized one must never leave the client.
  final String? note;

  /// E4-PERLINE: the line's own tier STAMP  copied CONCRETELY from the
  /// global tier at add time (B3) and never repriced afterwards. Null =
  /// unstamped (legacy/restored lines): pricing falls back to the PASSED
  /// strategy (today's behavior, byte-identical).
  final QuoteTier? tier;
  CartLine({required this.product, required this.qty, this.note, this.tier}) {
    final n = note;
    if (n != null && n.length > maxNoteLength) {
      throw ArgumentError(
        'note exceeds CartLine.maxNoteLength ($maxNoteLength): '
        '${n.length} chars',
      );
    }
  }

  /// E4-PERLINE: tier-aware line total  the line prices at ITS resolved
  /// tier (stamp wins; an unstamped line rides the passed strategy, which
  /// still carries the quote default). WholesaleStrategy.price already
  /// falls back to retail per-row, so a wholesale-stamped line on a
  /// retail-only product stays honest.
  double total(PriceStrategy s) {
    final effective =
        tier ??
        (s is WholesaleStrategy ? QuoteTier.wholesale : QuoteTier.retail);
    final PriceStrategy line = effective == QuoteTier.wholesale
        ? WholesaleStrategy()
        : RetailStrategy();
    return line.price(product) * qty;
  }

  @override
  List<Object?> get props => [product, qty, note, tier];
}
