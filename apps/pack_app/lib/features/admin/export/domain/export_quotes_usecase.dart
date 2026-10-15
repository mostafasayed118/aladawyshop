import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../data/archive_xlsx_writer.dart';
import '../../data/pack_admin_repository.dart';
import 'quote_export_failure.dart';
import 'quote_export_headers.dart';
import 'quote_export_row.dart';
import 'xlsx_writer.dart';

/// Exports ALL incoming admin quotes (no filters  MVP) into a single xlsx
/// sheet. An empty quote list is a SUCCESS producing a headers-only file,
/// never a failure.
///
/// PACK-GROUP-VERIFY: the fetch carries an EXPLICIT [exportRowCap]  the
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
      // SWEEP-1 T-E: the production writer's sheet build runs OFF the UI
      // isolate compute job (the quote-PDF isolate-job precedent: pure
      // data in, Uint8List out). Any other injected writer keeps
      // today's inline call (the sealed test fakes stay byte-identical).
      final bytes = _writer is ArchiveXlsxWriter
          ? await compute(_buildQuotesSheetJob, (rows, headers))
          : _writer.buildQuotesSheet(rows, headers);
      return Right(bytes);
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

/// SWEEP-1 T-E isolate job: MUST stay top-level (compute() requires a
/// top-level / static callback) and pure data in/out  rows + headers go
/// in, the xlsx bytes come back. The concrete writer is const-torn up
/// here because the use case routes through this job ONLY when the
/// injected writer IS the production [ArchiveXlsxWriter] (same inputs,
/// same bytes as the inline path: buildQuotesSheet is pure).
Uint8List _buildQuotesSheetJob(
  (List<QuoteExportRow>, QuoteExportHeaders) input,
) => const ArchiveXlsxWriter().buildQuotesSheet(input.$1, input.$2);
