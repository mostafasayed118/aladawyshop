/// Localized column labels + sheet title, supplied by the caller (the
/// future UI builds it from `context.str`) so the export layer hardcodes
/// no display strings. Column ORDER is fixed by [QuoteExportRow.cells] —
/// keep `columns` in the same order.
class QuoteExportHeaders {
  final String sheetName;
  final String reference;
  final String customer;
  final String company;
  final String product;
  final String quantity;
  final String email;
  final String phone;
  final String notes;
  final String date;

  const QuoteExportHeaders({
    required this.sheetName,
    required this.reference,
    required this.customer,
    required this.company,
    required this.product,
    required this.quantity,
    required this.email,
    required this.phone,
    required this.notes,
    required this.date,
  });

  /// Labels in the exact column order the sheet is written in.
  List<String> get columns => [
    reference,
    customer,
    company,
    product,
    quantity,
    email,
    phone,
    notes,
    date,
  ];
}
