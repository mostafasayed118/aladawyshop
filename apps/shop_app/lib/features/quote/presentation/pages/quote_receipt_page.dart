import 'dart:io';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/services/quote_pdf.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/injection.dart';

/// TASK SHOP-RECEIPT (audit option B — client-only): the receipt for one
/// locally persisted quote. Reads ONLY local rows — quotes via
/// [QuoteRepository.byId], items via [QuoteItemRepository.byQuote], product
/// names from the shelf, and the outbox row for the sync badge. No new
/// server surface (the quotes table has no owner column and
/// `push_create_quote` is frozen — QUOTES-AUDIT).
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
/// queued (drafts never enqueued; the submit flow always does).
Future<QuoteSyncState> resolveQuoteSyncState(
  AppDatabase db,
  CompanyConfig company,
  String quoteId,
) async {
  final row =
      await (db.select(db.syncOutbox)..where(
            (t) =>
                t.companyId.equals(company.companyId) &
                t.entityType.equals('quote') &
                t.entityId.equals(quoteId),
          ))
          .getSingleOrNull();
  return quoteSyncStateFor(row?.status);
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

/// Infers the submission tier from the stored snapshot sum: the client
/// computes the tier total FROM the same snapshots (quote_service), so the
/// sum equals exactly one of the two stored totals. Wholesale <= retail per
/// product, so the totals alone cannot disambiguate.
bool isWholesaleTier({
  required double snapshotSum,
  required double totalRetail,
  required double totalWholesale,
}) => (snapshotSum - totalWholesale).abs() <= (snapshotSum - totalRetail).abs();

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

/// Amiri ships as a bundled asset — load ONCE per process (audit #3, same
/// cache pattern as the cart page). PDF output is unchanged.
Future<ByteData>? _amiriFontCache;
Future<ByteData> _amiriFont() =>
    _amiriFontCache ??= rootBundle.load('assets/fonts/Amiri-Regular.ttf');

class QuoteReceiptPage extends StatefulWidget {
  final String quoteId;

  const QuoteReceiptPage({super.key, required this.quoteId});

  @override
  State<QuoteReceiptPage> createState() => _QuoteReceiptPageState();
}

class _QuoteReceiptPageState extends State<QuoteReceiptPage> {
  // CQ-03: future hoisted out of build — theme/locale rebuilds must not
  // re-fire the queries.
  late final Future<QuoteReceiptData?> _data = _load();

  // TASK SHOP-QUOTE-RETRY: `true` between the tap and the re-derive — the
  // badge is pinned to queued (the row flips to pending inside the cubit).
  // Fresh post-retry truth, resolved from the outbox row once the attempt
  // returns (synced on success / queued while offline / failed again).
  bool _retrying = false;
  QuoteSyncState? _syncOverride;

  Future<QuoteReceiptData?> _load() async {
    // TASK 34-P5: the shelf rows come through the shell-scoped CatalogCubit
    // — the page no longer reaches into the service locator for products.
    // Read BEFORE the first await (no BuildContext across async gaps).
    final shelf = await context.read<CatalogCubit>().allProducts();
    final db = sl<AppDatabase>();
    final company = sl<CompanyConfig>();
    final quote = await sl<QuoteRepository>().byId(widget.quoteId);
    if (quote == null) return null;
    final items = await sl<QuoteItemRepository>().byQuote(quote.id);
    // Receipts reference the LOCAL product id; the shelf join is read-time.
    final products = {for (final p in shelf) p.id: p};
    // SHOP-CLIENT (task 2): a server lifecycle status (confirmed/ordered/
    // cancelled) overrides the outbox badge; 'sent' falls back to it.
    final syncState = quoteSyncStateForQuote(
      status: quote.status,
      sync: await resolveQuoteSyncState(db, company, quote.id),
    );
    return QuoteReceiptData(
      quote: quote,
      items: items,
      products: products,
      syncState: syncState,
    );
  }

  /// Re-renders the printable PDF from the STORED snapshots (not live
  /// prices — prices move, receipts don't). Tier label comes from
  /// [QuoteReceiptData.wholesale].
  Future<Uint8List?> _buildPdf(QuoteReceiptData data) async {
    try {
      final str = context.str;
      return await buildQuotePdf(
        fontBytes: await _amiriFont(),
        str: str,
        lines: [
          for (final i in data.items)
            QuotePdfLine(
              code: data.products[i.productId]?.code ?? '—',
              name: str.productName(
                data.products[i.productId]?.nameAr ?? '—',
                data.products[i.productId]?.nameEn ?? '—',
              ),
              qty: i.qty,
              unitPrice: i.priceSnapshot,
              note: i.note,
            ),
        ],
        wholesale: data.wholesale,
        issuedAt: DateTime.fromMillisecondsSinceEpoch(data.quote.createdAt),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _previewPdf(QuoteReceiptData data) async {
    final bytes = await _buildPdf(data);
    if (bytes == null || !mounted) return;
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  /// share_plus v13 needs a real file on disk (cart-page lesson) — bytes go
  /// to the temp dir first; the cover text rides along in [ShareParams].
  Future<void> _sharePdf(QuoteReceiptData data) async {
    final bytes = await _buildPdf(data);
    if (bytes == null || !mounted) return;
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/quote-$stamp.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          text: context.str.quoteShareCover,
        ),
      );
    } catch (_) {
      // Share sheet unavailable — no-op rather than a dead-end error.
    }
  }

  /// TASK SHOP-QUOTE-RETRY: the only exit from a stranded receipt. Delegates
  /// to [SyncCubit.retryFailed] via context (no new cubit, no engine change);
  /// double-tap safe — the button hides itself on the first frame. When the
  /// attempt returns, the badge re-derives from the outbox row.
  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await context.read<SyncCubit>().retryFailed();
    if (!mounted) return;
    final fresh = await resolveQuoteSyncState(
      sl<AppDatabase>(),
      sl<CompanyConfig>(),
      widget.quoteId,
    );
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _syncOverride = fresh;
    });
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.shopQuoteReceiptTitle),
      body: FutureBuilder<QuoteReceiptData?>(
        future: _data,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data;
          if (data == null) {
            // Deep link to an unknown/local-absent quote — shop 404 copy +
            // back CTA, same shape as the product detail miss.
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(str.shopNotFound, textAlign: TextAlign.center),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                    child: Text(str.shopGoHome),
                  ),
                ],
              ),
            );
          }
          final syncState = _retrying
              ? QuoteSyncState.queued
              : (_syncOverride ?? data.syncState);
          return _ReceiptBody(
            data: data,
            syncState: syncState,
            onRetry: syncState == QuoteSyncState.failed ? _retry : null,
            onPreview: () => _previewPdf(data),
            onShare: () => _sharePdf(data),
          );
        },
      ),
    );
  }
}

class _ReceiptBody extends StatelessWidget {
  final QuoteReceiptData data;

  /// Displayed sync state — usually [QuoteReceiptData.syncState], overridden
  /// to queued while a retry runs / after one returns (SHOP-QUOTE-RETRY).
  final QuoteSyncState syncState;

  /// Non-null ONLY in the failed state — the retry CTA (SHOP-QUOTE-RETRY).
  final VoidCallback? onRetry;
  final VoidCallback onPreview;
  final VoidCallback onShare;

  const _ReceiptBody({
    required this.data,
    required this.syncState,
    required this.onPreview,
    required this.onShare,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final quote = data.quote;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                formatQuoteDate(str.pdfDate, quote.createdAt),
                style: tt.titleMedium,
              ),
            ),
            QuoteSyncBadge(state: syncState),
          ],
        ),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('quote_receipt_retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(str.shopQuoteRetry),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          child: Column(
            children: [
              for (final i in data.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    str.productName(
                      data.products[i.productId]?.nameAr ?? '—',
                      data.products[i.productId]?.nameEn ?? '—',
                    ),
                    style: tt.titleSmall,
                  ),
                  subtitle: Text(
                    '${i.qty} × ${formatEgp(i.priceSnapshot)} ${str.egp}',
                    style: tt.bodySmall,
                  ),
                  trailing: Text(
                    '${formatEgp(i.priceSnapshot * i.qty)} ${str.egp}',
                    style: tt.titleSmall,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${str.total} (${str.retail}): '
                  '${formatEgp(quote.totalRetail)} ${str.egp}',
                  style: tt.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${str.total} (${str.wholesale}): '
                  '${formatEgp(quote.totalWholesale)} ${str.egp}',
                  style: tt.titleSmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: onPreview,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(str.pdfPreview),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.share_outlined),
                label: Text(str.pdfShare),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => context.push('/home/quotes'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(str.shopQuotesTitle),
          ),
        ),
      ],
    );
  }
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
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
