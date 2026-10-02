import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:pack_app/features/admin/contact/contact_admin_repository.dart';
import 'package:pack_app/features/admin/export/data/archive_xlsx_writer.dart';
import 'package:pack_app/features/admin/export/domain/export_contact_messages_usecase.dart';
import 'package:pack_app/features/admin/export/domain/quote_export_failure.dart';

const _seedRow = {
  'ref': 'CM-2026-00001',
  'name': 'أحمد سيد',
  'email': 'ahmed@nile.com',
  'phone': '0100996057',
  'message': 'عايز عرض "مع" الطباعة & توصيل <سريع>',
  'created_at': '2026-09-29T16:40:00Z',
};

const _headers = ContactExportHeaders(
  sheetName: 'الرسايل',
  reference: 'المرجع',
  name: 'الاسم',
  email: 'البريد',
  phone: 'التليفون',
  message: 'الرسالة',
  date: 'التاريخ',
);

(Dio, DioAdapter) _mockedHttp() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.supabase.co/rest/v1'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}

ContactAdminRepository _contactRepo(Dio dio) =>
    ContactAdminRepository(dio: dio, tokenProvider: () async => 'test-jwt');

String _sheet(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  return utf8.decode(archive.findFile('xl/worksheets/sheet1.xml')!.content
      as List<int>);
}

void main() {
  group('ArchiveXlsxWriter.buildSheet (generic sheet — contact reuse)', () {
    test('writes header + data rows with the localized sheet name', () {
      final bytes = const ArchiveXlsxWriter().buildSheet(
        sheetName: 'الرسايل',
        headerRow: ['المرجع', 'الاسم'],
        rows: [
          ['CM-1', 'أحمد & سيد'],
        ],
      );
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);
      final workbook = utf8.decode(
        ZipDecoder()
            .decodeBytes(bytes)
            .findFile('xl/workbook.xml')!
            .content as List<int>,
      );
      expect(workbook, contains('الرسايل'));
      final sheet = _sheet(bytes);
      expect(sheet, contains('المرجع'));
      expect(sheet, contains('CM-1'));
      expect(sheet, contains('أحمد &amp; سيد'));
    });

    test('empty rows yield a headers-only sheet', () {
      final bytes = const ArchiveXlsxWriter().buildSheet(
        sheetName: 's',
        headerRow: ['a', 'b'],
        rows: const [],
      );
      final sheet = _sheet(bytes);
      expect(sheet, contains('<row r="1">'));
      expect(sheet, isNot(contains('<row r="2">')));
    });
  });

  group('ExportContactMessagesUseCase', () {
    test('success maps rows and produces real xlsx bytes', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, [_seedRow]),
      );
      final result = await ExportContactMessagesUseCase(
        repository: _contactRepo(dio),
        writer: const ArchiveXlsxWriter(),
      )(headers: _headers);

      expect(result.isRight(), isTrue);
      final sheet = _sheet(
        (result as Right<QuoteExportFailure, Uint8List>).value,
      );
      expect(sheet, contains('CM-2026-00001'));
      expect(sheet, contains('أحمد سيد'));
      expect(sheet, contains('ahmed@nile.com'));
      expect(sheet, contains('2026-09-29T16:40:00.000Z'));
      expect(sheet, contains('&amp;'));
      expect(sheet, contains('&lt;'));
    });

    test('empty list is a success: headers-only file', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, []),
      );
      final result = await ExportContactMessagesUseCase(
        repository: _contactRepo(dio),
        writer: const ArchiveXlsxWriter(),
      )(headers: _headers);

      expect(result.isRight(), isTrue);
      final sheet = _sheet(
        (result as Right<QuoteExportFailure, Uint8List>).value,
      );
      expect(sheet, isNot(contains('<row r="2">')));
    });

    test(
      'the fetch carries the FULL bounded-ALL cap — limit=10000, not the '
      '100-row repository default (PACK-GROUP-VERIFY truncation fix)',
      () async {
        final (dio, adapter) = _mockedHttp();
        // A strict query match: a wrong limit never finds a handler and the
        // request fails → the test goes red.
        adapter.onGet(
          '/pack_contact_messages',
          queryParameters: {
            'select': 'ref,name,email,phone,message,created_at',
            'order': 'created_at.desc',
            'limit': ExportContactMessagesUseCase.exportRowCap,
          },
          (server) => server.reply(200, []),
        );
        final result = await ExportContactMessagesUseCase(
          repository: _contactRepo(dio),
          writer: const ArchiveXlsxWriter(),
        )(headers: _headers);
        expect(result.isRight(), isTrue);
      },
    );

    test('401/403 maps to QuoteExportUnauthorized', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(401, {'error': 'unauthorized'}),
      );
      final result = await ExportContactMessagesUseCase(
        repository: _contactRepo(dio),
        writer: const ArchiveXlsxWriter(),
      )(headers: _headers);
      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportUnauthorized>(),
      );
    });

    test('transport failure maps to QuoteExportNetwork', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(500, {'error': 'boom'}),
      );
      final result = await ExportContactMessagesUseCase(
        repository: _contactRepo(dio),
        writer: const ArchiveXlsxWriter(),
      )(headers: _headers);
      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportNetwork>(),
      );
    });

    test('malformed row maps to QuoteExportBadResponse', () async {
      final (dio, adapter) = _mockedHttp();
      adapter.onGet(
        '/pack_contact_messages',
        (server) => server.reply(200, {'foo': 1}),
      );
      final result = await ExportContactMessagesUseCase(
        repository: _contactRepo(dio),
        writer: const ArchiveXlsxWriter(),
      )(headers: _headers);
      expect(
        (result as Left<QuoteExportFailure, Uint8List>).value,
        isA<QuoteExportBadResponse>(),
      );
    });
  });
}
