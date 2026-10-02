import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../data/pack_admin_repository.dart';
import 'quote_export_failure.dart';
import 'quote_export_headers.dart';
import 'quote_export_row.dart';
import 'xlsx_writer.dart';

/// Exports ALL incoming admin quotes (no filters — MVP) into a single xlsx
/// sheet. An empty quote list is a SUCCESS producing a headers-only file,
/// never a failure.
///
/// PACK-GROUP-VERIFY: the fetch carries an EXPLICIT [exportRowCap] — the
/// repository default (100) silently truncated the sheet. The cap is the
/// documented bounded-ALL contract of this MVP export.
class ExportQuotesUseCase {
  /// Upper bound on rows pulled for one export (mirrors
  /// [ExportContactMessagesUseCase.exportRowCap]).
  static const exportRowCap = 10000;

  final PackAdminRepository _repository;
  final XlsxWriter _writer;

  const ExportQuotesUseCase({required this._repository, required this._writer});
  Future<Either<QuoteExportFailure, Uint8List>> call({
    required QuoteExportHeaders headers,
  }) async {
    final List<PackAdminQuote> quotes;
    try {
      quotes = await _repository.fetchQuotes(limit: exportRowCap);
    } on PackAdminUnauthorized {
      return const Left(QuoteExportUnauthorized());
    } on FormatException {
      return const Left(QuoteExportBadResponse());
    } on DioException {
      return const Left(QuoteExportNetwork());
    }
    final rows = [for (final q in quotes) _toRow(q)];
    try {
      return Right(_writer.buildQuotesSheet(rows, headers));
    } catch (_) {
      return const Left(QuoteExportGeneration());
    }
  }

  QuoteExportRow _toRow(PackAdminQuote q) => QuoteExportRow(
    reference: q.reference,
    customer: q.fullName,
    company: q.company,
    product: q.product,
    quantity: q.quantity,
    email: q.email,
    phone: q.phone,
    notes: q.notes,
    createdAtMs: q.createdAt,
  );
}
