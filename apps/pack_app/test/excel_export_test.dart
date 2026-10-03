import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:pack_app/features/admin/data/pack_admin_repository.dart';
import 'package:pack_app/features/admin/export/data/archive_xlsx_writer.dart';
import 'package:pack_app/features/admin/export/domain/export_quotes_usecase.dart';
import 'package:pack_app/features/admin/export/domain/quote_export_failure.dart';
import 'package:pack_app/features/admin/export/domain/quote_export_headers.dart';
import 'package:pack_app/features/admin/export/domain/quote_export_row.dart';
import 'package:pack_app/features/admin/export/domain/xlsx_writer.dart';

const _seedRow = {
  'reference': 'PK-2026-10001',
  'product': 'flexible-rolls',
  'layers': '2',
  'shape': 'stand-up',
  'size': '250g',
  'material': 'foil-barrier',
  'finish': 'matte',
  'extras': ['zipper', 'hang-hole'],
  'quantity': '10000',
  'first_name': 'أحمد',
  'last_name': 'سيد',
  'company': 'شركة & <النيل>',
  'country': 'مصر',
  'email': 'ahmed@nile.com',
  'phone': '0100996057',
  'notes': 'عايز عرض "مع" الطباعة & توصيل <سريع>',
  'created_at': 1790700000000,
};

const _headers = QuoteExportHeaders(
  sheetName: 'طلبات',
  reference: 'رقم الطلب',
  customer: 'العميل',
  company: 'الشركة',
  product: 'المنتج',
  quantity: 'الكمية',
  email: 'البريد',
  phone: 'التليفون',
  notes: 'ملاحظات',
  date: 'التاريخ',
);

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.functions/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

/// Records the rows it was asked to encode — lets use-case tests assert the
/// mapping without depending on xlsx bytes.
class _RecordingWriter implements XlsxWriter {
  List<QuoteExportRow>? lastRows;
  QuoteExportHeaders? lastHeaders;
  final bool Function() shouldThrow;

  _RecordingWriter({this.shouldThrow = _neverThrow});

  static bool _neverThrow() => false;

  @override
  Uint8List buildQuotesSheet(
    List<QuoteExportRow> rows,
    QuoteExportHeaders headers,
  ) {
    if (shouldThrow()) throw const FormatException('writer boom');
    lastRows = rows;
    lastHeaders = headers;
    return Uint8List.fromList([1, 2, 3]);
  }
}

Uint8List _encode(List<QuoteExportRow> rows) =>
    const ArchiveXlsxWriter().buildQuotesSheet(rows, _headers);

String _part(Uint8List bytes, String name) {
  final archive = ZipDecoder().decodeBytes(bytes);
  return utf8.decode(archive.findFile(name)!.content as List<int>);
}

void main() {
  group('ArchiveXlsxWriter', () {
    final row = QuoteExportRow(
      reference: 'PK-2026-10001',
      customer: 'أحمد سيد',
      company: 'شركة & <النيل>',
      product: 'flexible-rolls',
      quantity: '10000',
      email: 'ahmed@nile.com',
      phone: '0100996057',
      notes: 'عايز عرض "مع" الطباعة & توصيل <سريع>',
      createdAtMs: 1790700000000,
    );

    test('produces bytes starting with the ZIP magic PK', () {
      final bytes = _encode([row]);
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);
    });

    test('contains the required OOXML parts', () {
      final names = ZipDecoder()
          .decodeBytes(_encode([row]))
          .map((f) => f.name)
          .toSet();
      expect(
        names,
        containsAll(const [
          '[Content_Types].xml',
          '_rels/.rels',
          'xl/workbook.xml',
          'xl/worksheets/sheet1.xml',
          'xl/_rels/workbook.xml.rels',
        ]),
      );
    });

    test('workbook carries the localized sheet name', () {
      expect(_part(_encode([row]), 'xl/workbook.xml'), contains('طلبات'));
    });

    test('header row is present', () {
      final sheet = _part(_encode([row]), 'xl/worksheets/sheet1.xml');
      for (final label in _headers.columns) {
        expect(sheet, contains(label));
      }
    });

    test('data row values land in the sheet, XML-escaped', () {
      final sheet = _part(_encode([row]), 'xl/worksheets/sheet1.xml');
      expect(sheet, contains('PK-2026-10001'));
      expect(sheet, contains('أحمد سيد'));
      expect(sheet, contains('0100996057'));
      expect(sheet, contains('2026-09-29T16:40:00.000Z'));
      expect(sheet, contains('&amp;'));
      expect(sheet, contains('&lt;'));
      expect(sheet, isNot(contains('<النيل>')));
    });

    test('escapes round-trip through a real unzip', () {
      final sheet = _part(_encode([row]), 'xl/worksheets/sheet1.xml');
      expect(
        sheet,
        contains('عايز عرض &quot;مع&quot; الطباعة &amp; توصيل &lt;سريع&gt;'),
      );
    });

    test(
      'multi-line/tab notes survive a real unzip intact '
      '(EXCEL-VERIFY: openpyxl 3.1.5 opens the generated file and the cell '
      'decodes to the exact original — xlsx analog of the RFC-4180 '
      'comma+quote/newline case; pack exports xlsx, no CSV path exists)',
      () {
        final notes = 'سطر أول\nسطر\tثانٍ  مع مسافات, و"اقتباس" & رموز <خاصة>';
        final multiline = QuoteExportRow(
          reference: 'PK-2026-10001',
          customer: 'أحمد سيد',
          company: 'شركة & <النيل>, "مصر"',
          product: 'flexible-rolls',
          quantity: '10000',
          email: 'ahmed@nile.com',
          phone: '0100996057',
          notes: notes,
          createdAtMs: 1790700000000,
        );
        final sheet = _part(_encode([multiline]), 'xl/worksheets/sheet1.xml');
        // xml:space="preserve" keeps the raw newline + tab + doubled spaces;
        // the five XML entities carry the quote/&/angle content.
        expect(
          sheet,
          contains(
            'سطر أول\nسطر\tثانٍ  مع مسافات, '
            'و&quot;اقتباس&quot; &amp; رموز &lt;خاصة&gt;',
          ),
        );
        expect(sheet, contains('شركة &amp; &lt;النيل&gt;, &quot;مصر&quot;'));
      },
    );

    test('empty list yields a headers-only valid file', () {
      final sheet = _part(_encode(const []), 'xl/worksheets/sheet1.xml');
      expect(sheet, contains('<row r="1">'));
      expect(sheet, isNot(contains('<row r="2">')));
      expect(_encode(const []), isNotEmpty);
    });

    test('row index follows the list order', () {
      final second = QuoteExportRow(
        reference: 'PK-2026-10002',
        customer: 'سارة',
        company: 'دلتا',
        product: 'stand-up-bags',
        quantity: '5000',
        email: 's@delta.com',
        phone: '01100000000',
        notes: '',
        createdAtMs: 1790786400000,
      );
      final sheet = _part(_encode([row, second]), 'xl/worksheets/sheet1.xml');
      expect(sheet, contains('<row r="2">'));
      expect(sheet, contains('<row r="3">'));
      expect(sheet, contains('PK-2026-10002'));
    });
  });

  group('ExportQuotesUseCase', () {
    test('success returns the writer bytes and mapped rows', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      final writer = _RecordingWriter();
      final useCase = ExportQuotesUseCase(
        repository: PackAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
        writer: writer,
      );

      final result = await useCase(headers: _headers);

      expect(result.isRight(), isTrue);
      expect(
        (result as Right<QuoteExportFailure, Uint8List>).value,
        Uint8List.fromList([1, 2, 3]),
      );
      expect(writer.lastRows, hasLength(1));
      final r = writer.lastRows!.single;
      expect(r.reference, 'PK-2026-10001');
      expect(r.customer, 'أحمد سيد');
      expect(r.company, 'شركة & <النيل>');
      expect(r.createdAtMs, 1790700000000);
      expect(writer.lastHeaders, same(_headers));
    });

    test('empty quote list is a success, writer receives no rows', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, []));
      final writer = _RecordingWriter();
      final useCase = ExportQuotesUseCase(
        repository: PackAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
        writer: writer,
      );

      final result = await useCase(headers: _headers);

      expect(result.isRight(), isTrue);
      expect(writer.lastRows, isEmpty);
    });

    test(
      'the fetch carries the FULL bounded-ALL cap — limit=10000, not the '
      '100-row repository default (PACK-GROUP-VERIFY truncation fix)',
      () async {
        final (dio, adapter) = _mockedHttp();
        // A strict query match: a wrong limit never finds a handler and the
        // request fails → the test goes red.
        adapter.onGet(
          '/pack_quotes',
          queryParameters: {
            'company_id': 'eq.pack',
            'select':
                'reference,product,layers,shape,size,material,finish,extras,'
                'quantity,first_name,last_name,company,country,email,phone,'
                'notes,created_at',
            'order': 'created_at.desc',
            'limit': ExportQuotesUseCase.exportRowCap,
          },
          (server) => server.reply(200, []),
        );
        final useCase = ExportQuotesUseCase(
          repository: PackAdminRepository(
            dio: dio,
            tokenProvider: () async => 'test-jwt',
          ),
          writer: _RecordingWriter(),
        );

        final result = await useCase(headers: _headers);

        expect(result.isRight(), isTrue);
      },
    );

    test('401 maps to QuoteExportUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(401, {'error': 'unauthorized'}),
      );
      final useCase = ExportQuotesUseCase(
        repository: PackAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
        writer: _RecordingWriter(),
      );

      final result = await useCase(headers: _headers);

      expect(result, isA<Left<QuoteExportFailure, Uint8List>>());
      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportUnauthorized>(),
      );
    });

    test('transport failure maps to QuoteExportNetwork', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_quotes',
        (server) => server.reply(500, {'error': 'boom'}),
      );
      final useCase = ExportQuotesUseCase(
        repository: PackAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
        writer: _RecordingWriter(),
      );

      final result = await useCase(headers: _headers);

      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportNetwork>(),
      );
    });

    test('malformed body maps to QuoteExportBadResponse', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, {'foo': 1}));
      final useCase = ExportQuotesUseCase(
        repository: PackAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
        writer: _RecordingWriter(),
      );

      final result = await useCase(headers: _headers);

      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportBadResponse>(),
      );
    });

    test('writer failure maps to QuoteExportGeneration', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet('/pack_quotes', (server) => server.reply(200, [_seedRow]));
      final useCase = ExportQuotesUseCase(
        repository: PackAdminRepository(
          dio: dio,
          tokenProvider: () async => 'test-jwt',
        ),
        writer: _RecordingWriter(shouldThrow: () => true),
      );

      final result = await useCase(headers: _headers);

      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportGeneration>(),
      );
    });
  });
}
