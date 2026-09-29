import 'dart:typed_data';

import 'quote_export_headers.dart';
import 'quote_export_row.dart';

/// Abstraction over the xlsx encoding step. The use case depends on this
/// interface, never on a concrete Excel library — swapping the writer
/// (e.g. to a commercial library) touches only the implementation.
abstract class XlsxWriter {
  Uint8List buildQuotesSheet(
    List<QuoteExportRow> rows,
    QuoteExportHeaders headers,
  );
}
