import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/domain/pricing.dart';

/// Quote submission — **عرض سعر بدون دفع** (like aladawyshop.com).
///
/// One atomic Drift transaction: `quotes` row + `quote_items` rows + one
/// `sync_outbox` row. All three writers share the single [AppDatabase]
/// connection from the composition root (injection registers it as both
/// [AppDatabase] and [SyncSchemaDb]), so a mid-transaction failure rolls
/// back everything — no orphan rows, ever.
///
/// Validation runs BEFORE the transaction: empty cart, non-positive qty,
/// or a product code unknown to this tenant all throw with zero writes.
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
  /// (same id → same outbox entity); defaults to uuid v4.
  Future<String> submitQuote({
    required List<CartLine> lines,
    required bool wholesale,
    String? quoteId,
  }) async {
    if (lines.isEmpty) throw ArgumentError('quote is empty');
    for (final l in lines) {
      if (l.qty <= 0) throw ArgumentError('qty must be positive: ${l.product.code}');
      final known = await products.byCode(l.product.code);
      if (known == null) throw StateError('unknown product for ${company.companyId}: ${l.product.code}');
    }

    final id = quoteId ?? _newId();
    final uid = await resolveUid?.call();
    final strategy = wholesale ? WholesaleStrategy() : RetailStrategy();
    final now = DateTime.now().millisecondsSinceEpoch;
    double retail = 0, whole = 0;
    for (final l in lines) {
      retail += l.product.retailPrice * l.qty;
      whole += (l.product.wholesalePrice ?? l.product.retailPrice) * l.qty;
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
        for (final l in lines)
          {'code': l.product.code, 'qty': l.qty, 'price': strategy.price(l.product)}
      ],
    });

    await quotes.db.transaction(() async {
      await quotes.db.into(quotes.db.quotes).insert(QuotesCompanion.insert(
            id: id,
            companyId: company.companyId,
            status: const Value('sent'),
            totalRetail: Value(retail),
            totalWholesale: Value(whole),
            createdAt: now,
          ));
      for (final l in lines) {
        await items.db.into(items.db.quoteItems).insert(QuoteItemsCompanion.insert(
              id: _newId(),
              companyId: company.companyId,
              quoteId: id,
              productId: l.product.id,
              qty: Value(l.qty),
              priceSnapshot: strategy.price(l.product),
            ));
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
