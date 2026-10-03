import 'package:equatable/equatable.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// One cart line — the [Product] row is snapshotted at add-time, so the
/// submitted `price_snapshot` is the price the user saw. Tier switches
/// recompute from the snapshot's two prices (same result, no reload).
/// S-15: the snapshot is display-only now — restore re-resolves FRESH rows
/// and submit re-resolves fresh money (CART-SUBMIT), so a line held open
/// across a pull may briefly show a stale price (accepted, display-only).
///
/// SHOP-DIP (S1): moved verbatim from the presentation cubit — the value
/// type lives in the domain layer so data/services code never imports
/// presentation/. The cubit re-exports it for existing call sites.
class CartLine extends Equatable {
  /// Per-line free-text note cap (T2a). The server answers 422 FINAL for a
  /// longer note (push_outbox_batch `invalid_lines`), so the client enforces
  /// the cap BEFORE submit — the UI field (T2b) reads this for `maxLength`.
  static const maxNoteLength = 280;

  final Product product;
  final int qty;

  /// Optional per-line note — null = none (the payload key is ALWAYS emitted,
  /// null when empty: MNT-09 key-set stays stable). The cap is enforced HERE
  /// (not an assert — release-safe too): the server answers 422 FINAL for a
  /// longer note, so an oversized one must never leave the client.
  final String? note;
  CartLine({required this.product, required this.qty, this.note}) {
    final n = note;
    if (n != null && n.length > maxNoteLength) {
      throw ArgumentError(
        'note exceeds CartLine.maxNoteLength ($maxNoteLength): '
        '${n.length} chars',
      );
    }
  }

  double total(PriceStrategy s) => s.price(product) * qty;

  @override
  List<Object?> get props => [product, qty, note];
}
