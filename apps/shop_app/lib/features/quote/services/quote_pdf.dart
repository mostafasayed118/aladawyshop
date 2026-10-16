import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shop_app/shared/data/pricing.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// One printable quote line  plain snapshot data, decoupled from the Drift
/// [Product] row so the builder (and its tests) never touch the database.
/// Prices are already tier-resolved by the caller ([PriceStrategy]).
class QuotePdfLine {
  final String code;
  final String name;
  final int qty;
  final double unitPrice;

  /// Optional per-line free-text note (T2a)  rendered UNDER the line item
  /// when non-blank; null/blank keeps the plain string cell (existing
  /// output is byte-shape-identical for note-less lines).
  final String? note;
  const QuotePdfLine({
    required this.code,
    required this.name,
    required this.qty,
    required this.unitPrice,
    this.note,
  });

  double get lineTotal => unitPrice * qty;

  /// True when a note exists AND carries content beyond whitespace —
  /// blank notes never render.
  bool get hasNote => note != null && note!.trim().isNotEmpty;
}

/// Builds the printable quote PDF (T11 final merge, phase 1).
///
/// Arabic rendering: the caller passes the bundled Amiri TTF bytes
/// (`assets/fonts/Amiri-Regular.ttf`, OFL  see `OFL-Amiri.txt` next to it),
/// so the document renders offline with zero runtime download. RTL shaping +
/// bidi ordering come from the `pdf` package itself (`bidi` dep), activated
/// via [pw.Directionality] rtl  verified by the raster gate, not by trust.
///
/// Font subsetting is automatic inside `pdf` (only used glyphs are embedded);
/// there is no opt-out API, so "no subsetting to disable"  the full TTF stays
/// in assets, the PDF carries the subset.
///
/// [compress] is true in production; tests pass false to assert structure
/// (ToUnicode map, font name, page count) on the uncompressed stream.
///
/// SHOP-CLIENT (tasks 1+3): the coupon discount and the delivery draft ride
/// as OPTIONAL display fields with neutral defaults  existing callers
/// (receipt re-render, old tests) keep byte-identical output. The totals
/// row shows the payable (subtotal − discount + fee) and a muted footer
/// block carries the delivery lines. All labels are data-only (coupon code,
/// user-typed address/slot note) or dedicated `str.*` getters  the footer
/// labels landed in L10N-GAPS (str.couponCode / deliveryAddress /
/// deliverySlot / deliveryFee).
/// SHOP-PERF P3: the whole `pw.Document` build + save runs OFF the UI
/// isolate (pdf/pw generation is pure Dart). The isolate boundary is
/// [_buildQuotePdfJob]  every argument is SENDABLE DATA: the
/// already-loaded font [ByteData] (never a live `pw.Font`), the plain
/// [AppStrings] strings, the snapshot [QuotePdfLine]s and scalars. Nothing
/// platform-backed (no drift rows, no contexts) crosses; the bytes come
/// back as plain data. Public signature + output are unchanged.
Future<Uint8List> buildQuotePdf({
  required ByteData fontBytes,
  required AppStrings str,
  required List<QuotePdfLine> lines,
  required bool wholesale,
  required DateTime issuedAt,
  String? couponCode,
  double discount = 0,
  String? deliveryAddress,
  String? deliverySlotNote,
  double? deliveryFee,

  /// B10-1: optional customer identity  renders under the date/tier row;
  /// null keeps the existing output byte-shape-identical.
  String? customerName,
  String? customerPhone,

  /// E4-PERLINE: a MIXED quote (per-line tiers disagree) labels the header
  /// tier line str.tierMixed (no new column  the per-line prices already
  /// ride the lines). Default false = byte-identical output.
  bool mixed = false,
  bool compress = true,
}) {
  return compute(_buildQuotePdfJob, (
    fontBytes: fontBytes,
    str: str,
    lines: lines,
    wholesale: wholesale,
    issuedAt: issuedAt,
    couponCode: couponCode,
    discount: discount,
    deliveryAddress: deliveryAddress,
    deliverySlotNote: deliverySlotNote,
    deliveryFee: deliveryFee,
    customerName: customerName,
    customerPhone: customerPhone,
    mixed: mixed,
    compress: compress,
  ));
}

/// The isolate job: MUST stay top-level (compute() requires a top-level /
/// static callback) and pure data in/out.
Future<Uint8List> _buildQuotePdfJob(
  ({
    ByteData fontBytes,
    AppStrings str,
    List<QuotePdfLine> lines,
    bool wholesale,
    DateTime issuedAt,
    String? couponCode,
    double discount,
    String? deliveryAddress,
    String? deliverySlotNote,
    double? deliveryFee,
    String? customerName,
    String? customerPhone,
    bool mixed,
    bool compress,
  })
  args,
) async {
  final fontBytes = args.fontBytes;
  final str = args.str;
  final lines = args.lines;
  final wholesale = args.wholesale;
  final issuedAt = args.issuedAt;
  final couponCode = args.couponCode;
  final discount = args.discount;
  final deliveryAddress = args.deliveryAddress;
  final deliverySlotNote = args.deliverySlotNote;
  final deliveryFee = args.deliveryFee;
  final customerName = args.customerName;
  final customerPhone = args.customerPhone;
  final mixed = args.mixed;
  final compress = args.compress;
  final font = pw.Font.ttf(fontBytes);
  final theme = pw.ThemeData.withFont(base: font);
  final doc = pw.Document(theme: theme, compress: compress);

  // Brand inks mirrored from adawy_ui AppColors (pdf has no Theme access).
  final bronzeDeep = PdfColor.fromInt(0xFF6B5738);
  final ink = PdfColor.fromInt(0xFF1C1F24);
  final muted = PdfColor.fromInt(0xFF8A8578);

  final headerStyle = pw.TextStyle(
    font: font,
    fontSize: 11,
    color: PdfColors.white,
  );
  final cellStyle = pw.TextStyle(font: font, fontSize: 10, color: ink);

  /// Note sub-line (T2a): smaller + muted so it reads as an annotation
  /// under the item, never as a second line item. Same Amiri font.
  final noteStyle = pw.TextStyle(font: font, fontSize: 9, color: muted);
  final total = lines.fold(0.0, (n, l) => n + l.lineTotal);
  // SHOP-CLIENT: only a positive fee counts; the payable never goes below 0.
  final fee = deliveryFee != null && deliveryFee > 0 ? deliveryFee : 0.0;
  final address = deliveryAddress?.trim(), slotNote = deliverySlotNote?.trim();
  final hasAddress = address != null && address.isNotEmpty;
  final hasSlotNote = slotNote != null && slotNote.isNotEmpty;
  final hasFooter = hasAddress || hasSlotNote || fee > 0;
  final payTotal = (total - discount + fee).clamp(0.0, double.infinity);
  final custName = customerName?.trim(), custPhone = customerPhone?.trim();
  final hasCustomer =
      (custName != null && custName.isNotEmpty) ||
      (custPhone != null && custPhone.isNotEmpty);

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      build: (pw.Context context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // B10-3: the bronze 'ع' medallion (same glyph the app icon
            // renders)  the quote carries a visual mark, not just text.
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Text(
                        str.brandName,
                        style: pw.TextStyle(
                          font: font,
                          fontSize: 12,
                          color: muted,
                        ),
                      ),
                      pw.Text(
                        str.quotePdfTitle,
                        style: pw.TextStyle(
                          font: font,
                          fontSize: 26,
                          color: bronzeDeep,
                        ),
                      ),
                      pw.Text(
                        str.brandTagline,
                        style: pw.TextStyle(
                          font: font,
                          fontSize: 10,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  width: 44,
                  height: 44,
                  decoration: pw.BoxDecoration(
                    color: bronzeDeep,
                    shape: pw.BoxShape.circle,
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    'ع',
                    style: pw.TextStyle(
                      font: font,
                      fontSize: 26,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: bronzeDeep, thickness: 1.5),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  '${str.pdfDate}: ${issuedAt.day}/${issuedAt.month}/${issuedAt.year}',
                  style: cellStyle,
                ),
                pw.Text(
                  // E4-PERLINE: mixed carts label the header tier line
                  // str.tierMixed (machine-honest; no new column).
                  mixed
                      ? str.tierMixed
                      : (wholesale ? str.wholesale : str.retail),
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 10,
                    color: bronzeDeep,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            // B10-1: the customer identity rides under the date/tier row —
            // name via label, phone as raw data (numbers need no label).
            if (hasCustomer) ...[
              if (custName != null && custName.isNotEmpty)
                pw.Text(
                  '${str.pdfCustomer}: $custName',
                  style: cellStyle,
                  textDirection: pw.TextDirection.rtl,
                ),
              if (custPhone != null && custPhone.isNotEmpty)
                pw.Text(custPhone, style: noteStyle),
              pw.SizedBox(height: 8),
            ],
            pw.TableHelper.fromTextArray(
              headers: [
                str.pdfCode,
                str.pdfItem,
                str.pdfQty,
                str.pdfPrice,
                str.total,
              ],
              data: [
                for (final l in lines)
                  [
                    l.code,
                    // T2a: a non-blank note renders UNDER the item name as a
                    // smaller muted line. fromTextArray accepts Widget cells
                    // verbatim (table_helper.dart `cell is Widget`); the
                    // rtl direction flags match the price cells explicitly —
                    // widget cells do NOT inherit tableDirection.
                    if (l.hasNote)
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisSize: pw.MainAxisSize.min,
                        children: [
                          pw.Text(
                            l.name,
                            style: cellStyle,
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.Text(
                            l.note!,
                            style: noteStyle,
                            textDirection: pw.TextDirection.rtl,
                          ),
                        ],
                      )
                    else
                      l.name,
                    '${l.qty}',
                    '${formatMoney(l.unitPrice)} ${str.egp}',
                    '${formatMoney(l.lineTotal)} ${str.egp}',
                  ],
              ],
              headerStyle: headerStyle,
              cellStyle: cellStyle,
              headerDecoration: pw.BoxDecoration(color: bronzeDeep),
              cellAlignment: pw.Alignment.centerRight,
              headerAlignment: pw.Alignment.centerRight,
              // Cells do NOT inherit the ambient Directionality (null falls
              // back to LTR inside fromTextArray)  pass rtl explicitly so
              // "48 ج.م" orders number-first like the Flutter UI.
              headerDirection: pw.TextDirection.rtl,
              tableDirection: pw.TextDirection.rtl,
            ),
            pw.SizedBox(height: 12),
            // L10N-FOLLOWUP (2026-10-02): the coupon row carries the
            // localized couponCode label  the code stays data, the engine
            // already clamped the discount to the subtotal.
            if (discount > 0)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(
                  '${str.couponCode}: ${couponCode == null || couponCode.isEmpty ? '' : '$couponCode '}'
                  '-${formatMoney(discount)} ${str.egp}',
                  style: noteStyle,
                ),
              ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Text(
                  '${str.total}: ${formatMoney(payTotal)} ${str.egp}',
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 14,
                    color: bronzeDeep,
                  ),
                ),
              ],
            ),
            // SHOP-CLIENT task 3: the in-memory delivery draft renders as a
            // muted footer UNDER the totals  address + slot note are
            // user-typed data (rtl, like the rest of the document) and the
            // fee rides as a signed amount. Nothing renders when unset.
            if (hasFooter)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 12),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Divider(color: muted, thickness: 0.5),
                    if (hasAddress)
                      pw.Text(
                        '${str.deliveryAddress}: $address',
                        style: noteStyle,
                        textDirection: pw.TextDirection.rtl,
                      ),
                    if (hasSlotNote)
                      pw.Text(
                        '${str.deliverySlot}: $slotNote',
                        style: noteStyle,
                        textDirection: pw.TextDirection.rtl,
                      ),
                    if (fee > 0)
                      pw.Text(
                        '${str.deliveryFee}: +${formatMoney(fee)} ${str.egp}',
                        style: noteStyle,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}
