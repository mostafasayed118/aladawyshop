import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';

/// CATALOG-UX round 10 (B10-5): CSV export of the quote history — the
/// office side (Excel/Sheets) gets the whole list as one data file.
///
/// Pure builder (no IO) so unit tests assert the text directly. Headers are
/// STABLE ENGLISH TOKENS, not localized copy: a CSV is a machine format
/// (column names feed spreadsheets/filters); localizing them breaks every
/// downstream consumer. Data VALUES stay verbatim.
String buildQuotesCsv({
  required List<Quote> quotes,
  required List<QuoteItem> items,
  required Map<String, Product> products,
}) {
  final itemsByQuote = <String, List<QuoteItem>>{};
  for (final i in items) {
    (itemsByQuote[i.quoteId] ??= []).add(i);
  }
  final sb = StringBuffer(
    'id,date,customer_name,customer_phone,tier,status,items,total\n',
  );
  // Newest first — same order the history list shows.
  final sorted = [...quotes]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  for (final q in sorted) {
    final quoteItems = itemsByQuote[q.id] ?? const <QuoteItem>[];
    final snapshotSum = quoteItems.fold<double>(
      0,
      (n, i) => n + i.priceSnapshot * i.qty,
    );
    final wholesale = isWholesaleTier(
      snapshotSum: snapshotSum,
      totalRetail: q.totalRetail,
      totalWholesale: q.totalWholesale,
    );
    final itemsText = [
      for (final i in quoteItems)
        '${products[i.productId]?.code ?? '—'} x${i.qty}',
    ].join('; ');
    sb.writeln(
      [
        _csvCell(q.id),
        _csvCell(
          DateTime.fromMillisecondsSinceEpoch(q.createdAt).toIso8601String(),
        ),
        _csvCell(q.customerName),
        _csvCell(q.customerPhone),
        wholesale ? 'wholesale' : 'retail',
        _csvCell(q.status),
        _csvCell(itemsText),
        _csvCell((wholesale ? q.totalWholesale : q.totalRetail).toString()),
      ].join(','),
    );
  }
  return sb.toString();
}

/// RFC 4180: quote a cell that carries a comma, quote or newline; doubled
/// quotes inside. Everything else rides verbatim.
String _csvCell(Object? value) {
  final s = value?.toString() ?? '';
  if (s.contains(RegExp(r'[",\r\n]'))) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

/// Same share_plus file pattern as the PDF (quote_share.dart): bytes go to
/// the temp dir first; an unavailable share sheet returns FALSE — the
/// caller surfaces the failure snackbar. Caller MUST fire-and-forget this
/// in tests (getTemporaryDirectory is an unmocked channel — FakeAsync
/// stall, round-8 lesson).
Future<bool> shareQuotesCsvFile(String csv, String coverText) async {
  try {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/quotes-$stamp.csv');
    await file.writeAsString(csv);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        text: coverText,
      ),
    );
    return true;
  } catch (_) {
    return false;
  }
}
