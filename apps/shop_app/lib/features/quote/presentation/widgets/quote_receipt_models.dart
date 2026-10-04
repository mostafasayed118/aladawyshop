// SHOP-TRIM (Session J): the PUBLIC sync/model surface of
// quote_receipt_page.dart moved VERBATIM into this library (sync enum +
// mappers + outbox resolvers + date formatter + receipt data + sync badge)
// — no behavior change. The page file re-exports this library, so every
// existing import site keeps compiling unedited.
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';

///
/// Sync badge source of truth: the outbox row enqueued in the SAME
/// transaction as the quote (`entityType: 'quote'`, [QuoteService]):
/// `acked` → synced, `failed` → push failed, anything else → queued.
/// TASK SHOP-QUOTE-RETRY: `failed` additionally renders a retry CTA that
/// hands the stranded row back to [SyncCubit.retryFailed] (manualRetry →
/// one push; offline-safe — rows wait as `pending` for the reconnect
/// trigger). While the retry runs the badge reads queued (the row IS
/// pending), and on return it re-derives from the row.

/// SHOP-CLIENT (task 2): `confirmed`/`ordered`/`cancelled` extend the
/// display mapping — UI badge ONLY. The local `quotes.status` column is
/// client-written ('sent') and no quotes pull exists yet, so real rows still
/// resolve through the outbox; these states activate when the server exposes
/// a status column for pull (SERVER-NEEDED in the task report — no Drift
/// schema change was made).
enum QuoteSyncState { queued, synced, failed, confirmed, ordered, cancelled }

QuoteSyncState quoteSyncStateFor(OutboxStatus? status) => switch (status) {
  OutboxStatus.acked => QuoteSyncState.synced,
  OutboxStatus.failed => QuoteSyncState.failed,
  _ => QuoteSyncState.queued,
};

/// CATALOG-UX round 6: the badge copy for a sync state — shared with the
/// history filter chips so the chips and badges never diverge.
String quoteSyncLabel(QuoteSyncState state, AppStrings str) => switch (state) {
  QuoteSyncState.synced => str.shopQuoteReceiptSynced,
  QuoteSyncState.confirmed => str.orderConfirmed,
  QuoteSyncState.failed => str.shopQuoteReceiptFailed,
  QuoteSyncState.cancelled => str.orderCancelled,
  QuoteSyncState.queued => str.shopQuoteReceiptQueued,
  QuoteSyncState.ordered => str.orderOrdered,
};

/// Server-side quote lifecycle values (exact strings proposed in the task
/// report's SERVER-NEEDED entry). Anything else — including the
/// client-written 'sent' — falls back to the outbox-derived [sync] state.
QuoteSyncState quoteSyncStateForQuote({
  required String? status,
  required QuoteSyncState sync,
}) => switch (status) {
  'confirmed' => QuoteSyncState.confirmed,
  'ordered' => QuoteSyncState.ordered,
  'cancelled' => QuoteSyncState.cancelled,
  _ => sync,
};

/// Resolves the outbox state of one local quote. A missing row still maps to
/// queued (drafts never enqueued; the submit flow always does). B11-6: a
/// quote can carry MULTIPLE outbox rows now (create + update ops) — the
/// NEWEST row wins (getSingleOrNull would throw on the second op).
Future<QuoteSyncState> resolveQuoteSyncState(
  AppDatabase db,
  CompanyConfig company,
  String quoteId,
) async {
  final rows =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.equals(quoteId),
          ))
          .get();
  if (rows.isEmpty) return quoteSyncStateFor(null);
  rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return quoteSyncStateFor(rows.first.status);
}

/// TASK 34-P2: batched variant of [resolveQuoteSyncState] for list pages —
/// ONE outbox query for N quotes. Ids absent from the map read as queued
/// (drafts are never enqueued; the submit flow always is).
Future<Map<String, QuoteSyncState>> resolveQuoteSyncStates(
  AppDatabase db,
  CompanyConfig company,
  Iterable<String> quoteIds,
) async {
  final ids = quoteIds.toList();
  if (ids.isEmpty) return const {};
  final rows =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.isIn(ids),
          ))
          .get();
  return {for (final r in rows) r.entityId: quoteSyncStateFor(r.status)};
}

String formatQuoteDate(String dateLabel, int epochMs) {
  String two(int v) => v.toString().padLeft(2, '0');
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  // Numeric + slash separators are locale-neutral (no intl dependency).
  return '$dateLabel: ${d.year}/${two(d.month)}/${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}';
}

/// One loaded receipt row: the quote, its items, and the joined shelf rows.
class QuoteReceiptData {
  final Quote quote;
  final List<QuoteItem> items;
  final Map<String, Product> products;
  final QuoteSyncState syncState;

  const QuoteReceiptData({
    required this.quote,
    required this.items,
    required this.products,
    required this.syncState,
  });

  double get snapshotSum =>
      items.fold(0, (n, i) => n + i.priceSnapshot * i.qty);

  bool get wholesale => isWholesaleTier(
    snapshotSum: snapshotSum,
    totalRetail: quote.totalRetail,
    totalWholesale: quote.totalWholesale,
  );
}

/// Outbox status chip — colorScheme-only surfaces (hard rule 2).
class QuoteSyncBadge extends StatelessWidget {
  final QuoteSyncState state;

  const QuoteSyncBadge({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    // L10N-FOLLOWUP (2026-10-02): the three lifecycle states use their
    // dedicated badge copy (orderConfirmed / orderOrdered / orderCancelled);
    // only the outbox states keep the receipt labels. Scheme-only
    // containers (hard rule 2).
    final (String label, Color bg, Color fg) = switch (state) {
      QuoteSyncState.synced => (
        str.shopQuoteReceiptSynced,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      QuoteSyncState.confirmed => (
        str.orderConfirmed,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      QuoteSyncState.failed => (
        str.shopQuoteReceiptFailed,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      QuoteSyncState.cancelled => (
        str.orderCancelled,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      QuoteSyncState.queued => (
        str.shopQuoteReceiptQueued,
        scheme.surfaceContainerHighest,
        scheme.onSurface,
      ),
      QuoteSyncState.ordered => (
        str.orderOrdered,
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        // R3: the badge rides unflexed Rows on the receipt + history rows —
        // one bounded line keeps inflated fonts from stretching it.
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
