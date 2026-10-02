import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/injection.dart';

/// TASK SHOP-RECEIPT (audit option B — client-only): the list of locally
/// persisted quotes (newest first). Each row shows its date, the
/// submission-tier total (inferred from the stored snapshot sum — see
/// [isWholesaleTier]) and the outbox sync badge; tapping pushes the receipt.
class QuotesHistoryPage extends StatefulWidget {
  const QuotesHistoryPage({super.key});

  @override
  State<QuotesHistoryPage> createState() => _QuotesHistoryPageState();
}

class _QuotesHistoryPageState extends State<QuotesHistoryPage> {
  // CQ-03: future hoisted out of build — theme/locale rebuilds must not
  // re-fire the queries. Non-final ONLY for the QUOTES-LIFECYCLE swap below
  // (still one explicit assignment per event, never re-fired by rebuilds).
  late Future<List<_HistoryRow>> _rows = _load();

  @override
  void initState() {
    super.initState();
    // QUOTES-LIFECYCLE (R3): ONE silent refresh when the page opens,
    // alongside the local load. It persists server lifecycle statuses into
    // the local rows; when it lands, the rows are re-derived so the badges
    // show the real states. Offline/401/no JWT = silent no-op inside the
    // service — no error UI, no new strings.
    unawaited(_refreshLifecycle());
  }

  Future<void> _refreshLifecycle() async {
    await sl<QuoteLifecycleService>().refreshStatuses();
    if (!mounted) return;
    final fresh = await _load();
    if (!mounted) return;
    // Pre-completed future: FutureBuilder keeps showing the current list for
    // the microtask until the swap — no spinner flash. (Block body: setState
    // forbids a callback that returns a Future — an arrow assignment would.)
    setState(() {
      _rows = Future<List<_HistoryRow>>.value(fresh);
    });
  }

  // TASK 34-P2: 3 queries per visit regardless of N (was 1 + 2N — per-quote
  // item reads + per-quote outbox reads): quotes page + items page + one
  // outbox `IN` query, joined in memory.
  Future<List<_HistoryRow>> _load() async {
    final quotes = await sl<QuoteRepository>().all();
    final itemsByQuote = <String, List<QuoteItem>>{};
    for (final i in await sl<QuoteItemRepository>().all()) {
      (itemsByQuote[i.quoteId] ??= []).add(i);
    }
    final syncStates = await resolveQuoteSyncStates(
      sl<AppDatabase>(),
      sl<CompanyConfig>(),
      quotes.map((q) => q.id),
    );
    final rows = <_HistoryRow>[];
    for (final q in quotes) {
      final items = itemsByQuote[q.id] ?? const <QuoteItem>[];
      final snapshotSum = items.fold<double>(
        0,
        (n, i) => n + i.priceSnapshot * i.qty,
      );
      final wholesale = isWholesaleTier(
        snapshotSum: snapshotSum,
        totalRetail: q.totalRetail,
        totalWholesale: q.totalWholesale,
      );
      rows.add(
        _HistoryRow(
          quote: q,
          // SHOP-CLIENT (task 2): a server lifecycle status overrides the
          // outbox badge (display-only — see quoteSyncStateForQuote).
          syncState: quoteSyncStateForQuote(
            status: q.status,
            sync: syncStates[q.id] ?? QuoteSyncState.queued,
          ),
          total: wholesale ? q.totalWholesale : q.totalRetail,
          wholesale: wholesale,
        ),
      );
    }
    rows.sort((a, b) => b.quote.createdAt.compareTo(a.quote.createdAt));
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.shopQuotesTitle),
      body: FutureBuilder<List<_HistoryRow>>(
        future: _rows,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snap.data ?? const [];
          if (rows.isEmpty) {
            return Center(
              child: Text(str.shopQuotesEmpty, textAlign: TextAlign.center),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.xl),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (_, i) => _row(context, rows[i]),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, _HistoryRow r) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/home/quotes/${r.quote.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  formatQuoteDate(str.pdfDate, r.quote.createdAt),
                  style: tt.titleSmall,
                ),
              ),
              QuoteSyncBadge(state: r.syncState),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${formatEgp(r.total)} ${str.egp}',
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow {
  final Quote quote;
  final QuoteSyncState syncState;
  final double total;
  final bool wholesale;

  const _HistoryRow({
    required this.quote,
    required this.syncState,
    required this.total,
    required this.wholesale,
  });
}
