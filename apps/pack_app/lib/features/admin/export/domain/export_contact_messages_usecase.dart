// ignore_for_file: prefer_initializing_formals
// (same as pack_admin_repository: named params at the call-site, `_` fields).
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../contact/contact_admin_repository.dart';
import '../data/archive_xlsx_writer.dart';
import 'quote_export_failure.dart';

/// Localized column labels + sheet title for the contact-messages export —
/// supplied by the caller (the UI builds it from `context.str`), same
/// contract as [QuoteExportHeaders]. Column order = [ExportContactRow.cells].
class ContactExportHeaders {
  final String sheetName;
  final String reference;
  final String name;
  final String email;
  final String phone;
  final String message;
  final String date;

  const ContactExportHeaders({
    required this.sheetName,
    required this.reference,
    required this.name,
    required this.email,
    required this.phone,
    required this.message,
    required this.date,
  });

  List<String> get columns => [
    reference,
    name,
    email,
    phone,
    message,
    date,
  ];
}

/// One flattened contact-message row — pure Dart, mirrors
/// [ContactAdminMessage] exactly (ref/name/email/phone/message/date).
class ExportContactRow {
  final String reference;
  final String name;
  final String email;
  final String phone;
  final String message;
  final int createdAtMs;

  const ExportContactRow({
    required this.reference,
    required this.name,
    required this.email,
    required this.phone,
    required this.message,
    required this.createdAtMs,
  });

  /// Same deterministic UTC ISO-8601 stamp policy as QuoteExportRow.
  String get dateIso => DateTime.fromMillisecondsSinceEpoch(
    createdAtMs,
    isUtc: true,
  ).toIso8601String();

  List<String> get cells => [
    reference,
    name,
    email,
    phone,
    message,
    dateIso,
  ];
}

/// Exports ALL incoming contact messages (no filters — MVP, mirrors
/// [ExportQuotesUseCase]) into a single xlsx sheet through the SAME
/// [ArchiveXlsxWriter]. An empty list is a SUCCESS producing a
/// headers-only file, never a failure.
///
/// PACK-GROUP-VERIFY: the fetch carries an EXPLICIT [exportRowCap] — the
/// repository default (100) silently truncated the sheet. The cap is the
/// documented bounded-ALL contract of this MVP export.
class ExportContactMessagesUseCase {
  /// Upper bound on rows pulled for one export — an honest bounded-ALL
  /// (the console list itself pages at 100; an export walking back months
  /// of history stays far below this).
  static const exportRowCap = 10000;

  final ContactAdminRepository _repository;
  final ArchiveXlsxWriter _writer;

  const ExportContactMessagesUseCase({
    required ContactAdminRepository repository,
    required ArchiveXlsxWriter writer,
  }) : _repository = repository,
       _writer = writer;

  Future<Either<QuoteExportFailure, Uint8List>> call({
    required ContactExportHeaders headers,
  }) async {
    final List<ContactAdminMessage> messages;
    try {
      messages = await _repository.fetchMessages(limit: exportRowCap);
    } on ContactAdminUnauthorized {
      return const Left(QuoteExportUnauthorized());
    } on FormatException {
      return const Left(QuoteExportBadResponse());
    } on DioException {
      return const Left(QuoteExportNetwork());
    }
    final rows = [
      for (final m in messages)
        ExportContactRow(
          reference: m.ref,
          name: m.name,
          email: m.email,
          phone: m.phone,
          message: m.message,
          createdAtMs: m.createdAt,
        ),
    ];
    try {
      return Right(
        _writer.buildSheet(
          sheetName: headers.sheetName,
          headerRow: headers.columns,
          rows: [for (final r in rows) r.cells],
        ),
      );
    } catch (_) {
      return const Left(QuoteExportGeneration());
    }
  }
}
