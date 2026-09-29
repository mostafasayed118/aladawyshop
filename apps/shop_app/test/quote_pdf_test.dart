import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/quote/services/quote_pdf.dart';

/// T11 phase 1: the quote PDF must embed the bundled Amiri font with a
/// ToUnicode map (extractable/searchable Arabic) on a single A4 page.
/// `compress: false` exposes the streams for structural asserts; production
/// uses the default compressed output (same document, smaller bytes).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ByteData> fontBytes() =>
      rootBundle.load('assets/fonts/Amiri-Regular.ttf');

  const lines = [
    QuotePdfLine(code: 'CRY-48', name: 'لاصق كريستال', qty: 2, unitPrice: 48),
    QuotePdfLine(code: 'FOIL-10', name: 'رول فويل 10م', qty: 1, unitPrice: 120),
  ];

  Future<String> rawPdf(AppStrings str, {bool wholesale = false}) async {
    final bytes = await buildQuotePdf(
      fontBytes: await fontBytes(),
      str: str,
      lines: lines,
      wholesale: wholesale,
      issuedAt: DateTime(2026, 9, 29),
      compress: false,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    return String.fromCharCodes(bytes);
  }

  int pageCount(String raw) =>
      RegExp(r'/Type\s*/Page[^s]').allMatches(raw).length;

  test('AR quote embeds Amiri subset + ToUnicode on one page', () async {
    final raw = await rawPdf(const AppStrings('ar'));
    // Subsetted embedded font (only used glyphs — full TTF stays in assets).
    expect(raw, contains('Amiri'));
    expect(raw, contains('/FontFile2'));
    // Text stays extractable: shaping is glyph-level, mapping is preserved.
    expect(raw, contains('/ToUnicode'));
    expect(pageCount(raw), 1);
  });

  test('EN quote renders on one page', () async {
    final raw = await rawPdf(const AppStrings('en'), wholesale: true);
    expect(raw, contains('Amiri'));
    expect(pageCount(raw), 1);
  });

  test('empty cart still produces a valid single page', () async {
    final bytes = await buildQuotePdf(
      fontBytes: await fontBytes(),
      str: const AppStrings('ar'),
      lines: const [],
      wholesale: false,
      issuedAt: DateTime(2026, 9, 29),
      compress: false,
    );
    final raw = String.fromCharCodes(bytes);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(pageCount(raw), 1);
  });

  test('compressed production output is a valid smaller PDF', () async {
    Future<Uint8List> build({required bool compress}) async =>
        buildQuotePdf(
          fontBytes: await fontBytes(),
          str: const AppStrings('ar'),
          lines: lines,
          wholesale: false,
          issuedAt: DateTime(2026, 9, 29),
          compress: compress,
        );
    final zipped = await build(compress: true);
    final plain = await build(compress: false);
    expect(String.fromCharCodes(zipped.take(5)), '%PDF-');
    // Subset embedding is efficient (used glyphs only + deflate ≈ 12KB).
    expect(zipped.lengthInBytes, greaterThan(8000));
    expect(zipped.lengthInBytes, lessThan(plain.lengthInBytes));
  });
}
