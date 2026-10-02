import 'quote_export_headers.dart';

/// One flattened quote row for the export sheet — pure Dart, no Drift, no
/// UI, no Excel knowledge. Fields mirror exactly what [PackAdminQuote]
/// carries; the pack quote has no status / line items / total, so none
/// appear here (documented deviation from the task's suggested fields).
class QuoteExportRow {
  final String reference;
  final String customer;
  final String company;
  final String product;
  final String quantity;
  final String email;
  final String phone;
  final String notes;
  final int createdAtMs;

  const QuoteExportRow({
    required this.reference,
    required this.customer,
    required this.company,
    required this.product,
    required this.quantity,
    required this.email,
    required this.phone,
    required this.notes,
    required this.createdAtMs,
  });

  /// Deterministic UTC ISO-8601 stamp — deliberate: no locale formatting
  /// inside the export layer (sheet stays locale-neutral and testable).
  String get dateIso => DateTime.fromMillisecondsSinceEpoch(
    createdAtMs,
    isUtc: true,
  ).toIso8601String();

  /// Cell values in the exact column order of [QuoteExportHeaders.columns].
  List<String> get cells => [
    reference,
    customer,
    company,
    product,
    quantity,
    email,
    phone,
    notes,
    dateIso,
  ];
}
