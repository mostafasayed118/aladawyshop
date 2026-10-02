import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../domain/quote_export_headers.dart';
import '../domain/quote_export_row.dart';
import '../domain/xlsx_writer.dart';

/// Minimal OOXML (.xlsx) writer on top of `archive`: ONE sheet, header row
/// + one row per quote, inline strings only — no sharedStrings, no styles,
/// no formulas, no merged cells (deliberate MVP scope). The produced parts
/// are the minimal set Excel/LibreOffice require. Every text node is
/// XML-escaped, so arbitrary quote content cannot break the sheet.
class ArchiveXlsxWriter implements XlsxWriter {
  const ArchiveXlsxWriter();

  static const _xmlDecl =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  static const _mainNs =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const _pkgRelsNs =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  static const _officeDocRel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

  @override
  Uint8List buildQuotesSheet(
    List<QuoteExportRow> rows,
    QuoteExportHeaders headers,
  ) => buildSheet(
    sheetName: headers.sheetName,
    headerRow: headers.columns,
    rows: [for (final r in rows) r.cells],
  );

  /// The generic single-sheet build the quote export delegates to — reused
  /// verbatim by the contact-messages export (TASK PACK-EXPORT-WIRING).
  /// Same minimal-OOXML contract: one sheet, header + data rows, inline
  /// escaped strings.
  Uint8List buildSheet({
    required String sheetName,
    required List<String> headerRow,
    required List<List<String>> rows,
  }) {
    final sheet = StringBuffer(_xmlDecl)
      ..write('<worksheet xmlns="$_mainNs"><sheetData>');
    _writeRow(sheet, 1, headerRow);
    for (var i = 0; i < rows.length; i++) {
      _writeRow(sheet, i + 2, rows[i]);
    }
    sheet.write('</sheetData></worksheet>');

    final archive = Archive()
      ..add(ArchiveFile.string('[Content_Types].xml', _contentTypes))
      ..add(ArchiveFile.string('_rels/.rels', _rootRels))
      ..add(
        ArchiveFile.string(
          'xl/workbook.xml',
          _workbook(_escape(sheetName)),
        ),
      )
      ..add(ArchiveFile.string('xl/_rels/workbook.xml.rels', _workbookRels))
      ..add(ArchiveFile.string('xl/worksheets/sheet1.xml', sheet.toString()));
    return ZipEncoder().encodeBytes(archive);
  }

  void _writeRow(StringBuffer sheet, int index, List<String> cells) {
    sheet.write('<row r="$index">');
    for (var c = 0; c < cells.length; c++) {
      sheet
        ..write(
          '<c r="${_columnLetter(c)}$index" t="inlineStr">'
          '<is><t xml:space="preserve">',
        )
        ..write(_escape(cells[c]))
        ..write('</t></is></c>');
    }
    sheet.write('</row>');
  }

  /// 0 -> A, 25 -> Z, 26 -> AA (rows here stay far below, kept generic).
  String _columnLetter(int index) {
    var i = index;
    final out = StringBuffer();
    do {
      out.write(String.fromCharCode(65 + i % 26));
      i = i ~/ 26 - 1;
    } while (i >= 0);
    return out.toString().split('').reversed.join();
  }

  String _escape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  String get _contentTypes =>
      '$_xmlDecl'
      '<Types xmlns="$_pkgRelsNs">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '</Types>';

  String get _rootRels =>
      '$_xmlDecl'
      '<Relationships xmlns="$_pkgRelsNs">'
      '<Relationship Id="rId1" Type="$_officeDocRel/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  String _workbook(String escapedSheetName) =>
      '$_xmlDecl'
      '<workbook xmlns="$_mainNs" xmlns:r="$_officeDocRel">'
      '<sheets><sheet name="$escapedSheetName" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>';

  String get _workbookRels =>
      '$_xmlDecl'
      '<Relationships xmlns="$_pkgRelsNs">'
      '<Relationship Id="rId1" Type="$_officeDocRel/worksheet" Target="worksheets/sheet1.xml"/>'
      '</Relationships>';
}
