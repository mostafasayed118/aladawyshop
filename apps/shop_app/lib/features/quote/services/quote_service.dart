import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// Soft-deleted rows block the whole submit — the cart is retained and the
/// page names [codes] via `str.quoteBlockedDeleted`.
class QuoteSoftDeletedException implements Exception {
  final List<String> codes;
  const QuoteSoftDeletedException(this.codes);
  @override
  String toString() => 'QuoteSoftDeletedException: ${codes.join(', ')}';
}

/// Vanished codes (no products row) are auto-stripped by the page — no submit,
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

/// minQty/qtyMultiple floors block the whole submit — the page names each
/// code + required qty via `str.quoteFloor`. Stepper UI is unchanged.
class QuoteFloorException implements Exception {
  final List<QuoteFloorViolation> violations;
  const QuoteFloorException(this.violations);
  @override
  String toString() =>
      'QuoteFloorException: ${violations.map((v) => v.code).join(', ')}';
}

/// Resolved submit line — the FRESH products row + the cart qty.
class _FreshLine {
  final Product product;
  final int qty;
  const _FreshLine({required this.product, required this.qty});
}

/// Quote submission — **عرض سعر بدون دفع** (like aladawyshop.com).
///
/// One atomic Drift transaction: `quotes` row + `quote_items` rows + one
/// `sync_outbox` row. All three writers share the single [AppDatabase]
/// connection from the composition root (injection registers it as both
/// [AppDatabase] and [SyncSchemaDb]), so a mid-transaction failure rolls
/// back everything — no orphan rows, ever.
///
/// CART-SUBMIT (S-15): the money path is FRESH — totals, `priceSnapshot` and
/// the outbox payload all come from the current products rows, never from the
/// CartLine snapshots (the on-screen cart may go stale while the app stays
/// open across a pull — accepted, display-only). Guards run BEFORE the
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
  /// `ShopAuthUid`). Null = demo/offline gate — the server writes user_id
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
  /// until success — a new id is minted only after a successful submit.
  Future<String> submitQuote({
    required List<CartLine> lines,
    required bool wholesale,
    String? quoteId,
  }) async {
    if (lines.isEmpty) throw ArgumentError('quote is empty');
    for (final l in lines) {
      if (l.qty <= 0) {
        throw ArgumentError('qty must be positive: ${l.product.code}');
      }
    }

    // Resolve every line against the FRESH products row (money path).
    final vanished = <String>[];
    final softDeleted = <String>[];
    final floors = <QuoteFloorViolation>[];
    final fresh = <_FreshLine>[];
    for (final l in lines) {
      final row = await products.byCode(l.product.code);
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
      fresh.add(_FreshLine(product: row, qty: l.qty));
    }

    // Guard order: vanished strips first (page removes them, keeps the rest);
    // the next attempt then surfaces soft-delete / floor blocks on survivors.
    if (vanished.isNotEmpty) throw QuoteVanishedException(vanished);
    if (softDeleted.isNotEmpty) throw QuoteSoftDeletedException(softDeleted);
    if (floors.isNotEmpty) throw QuoteFloorException(floors);

    final id = quoteId ?? _newId();
    final uid = await resolveUid?.call();
    final strategy = wholesale ? WholesaleStrategy() : RetailStrategy();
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
      // QUOTES-PULL: owner attribution — the signed-in auth uid; null keeps
      // the legacy ownerless row (server is NULL-tolerant).
      'user_id': uid,
      'tier': wholesale ? 'wholesale' : 'retail',
      'total': total,
      'lines': [
        for (final f in fresh)
          {
            'code': f.product.code,
            'qty': f.qty,
            'price': strategy.price(f.product),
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
              createdAt: now,
            ),
          );
      for (final f in fresh) {
        await items.db
            .into(items.db.quoteItems)
            .insert(
              QuoteItemsCompanion.insert(
                id: _newId(),
                companyId: company.companyId,
                quoteId: id,
                productId: f.product.id,
                qty: Value(f.qty),
                priceSnapshot: strategy.price(f.product),
              ),
            );
      }
      await outbox.enqueue(
        entityType: 'quote',
        entityId: id,
        operation: SyncOperation.create,
        payloadJson: payload,
      );
    });
    return id;
  }
}
