import 'dart:io';
import 'dart:typed_data';

import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/features/quote/services/quote_pdf.dart';

Future<ByteData>? _amiriFontCache;

/// The bundled Amiri TTF (OFL  see assets/fonts/OFL-Amiri.txt), loaded once.
Future<ByteData> amiriFont() =>
    _amiriFontCache ??= rootBundle.load('assets/fonts/Amiri-Regular.ttf');

/// CATALOG-UX round 7: builds the printable PDF from STORED snapshots
/// (prices move, receipts don't)  shared by the receipt page and the
/// history-row share. Null = build failure; callers stay silent (receipt
/// convention).
Future<Uint8List?> buildQuotePdfFromSnapshot({
  required Quote quote,
  required List<QuoteItem> items,
  required Map<String, Product> products,
  required bool wholesale,
  required AppStrings str,

  /// E4-PERLINE: mixed carts (item tiers disagree) label the PDF header
  /// tier line str.tierMixed. Default false = unchanged output.
  bool mixed = false,
}) async {
  try {
    return await buildQuotePdf(
      fontBytes: await amiriFont(),
      str: str,
      lines: [
        for (final i in items)
          QuotePdfLine(
            code: products[i.productId]?.code ?? '—',
            name: str.productName(
              products[i.productId]?.nameAr ?? '—',
              products[i.productId]?.nameEn ?? '—',
            ),
            qty: i.qty,
            unitPrice: i.priceSnapshot,
            note: i.note,
          ),
      ],
      wholesale: wholesale,
      mixed: mixed,
      issuedAt: DateTime.fromMillisecondsSinceEpoch(quote.createdAt),
      // B10-1: the customer identity rides from the stored row.
      customerName: quote.customerName,
      customerPhone: quote.customerPhone,
    );
  } catch (_) {
    return null;
  }
}

/// share_plus v13 needs a real file on disk (cart-page lesson)  bytes go
/// to the temp dir first; the cover text rides along. An unavailable share
/// sheet returns FALSE (the caller surfaces `pdfShareFail`) rather than a
/// dead-end error.
Future<bool> shareQuotePdfFile(Uint8List bytes, String coverText) async {
  try {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/quote-$stamp.pdf');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        text: coverText,
      ),
    );
    return true;
  } catch (_) {
    // Share sheet unavailable  caller decides the feedback.
    return false;
  }
}
