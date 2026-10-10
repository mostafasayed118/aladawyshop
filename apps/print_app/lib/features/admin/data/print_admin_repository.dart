import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

/// One incoming quote request, exactly as stored in `print_quotes`
/// (payload contract v1 — the 12 capture fields + reference/created_at).
class PrintAdminQuote {
  final String reference;
  final String fromProduct;
  final String paper;
  final String size;
  final String customSize;
  final String finish;
  final String quantity;
  final String firstName;
  final String lastName;
  final String company;
  final String email;
  final String phone;
  final String notes;
  final int createdAt; // epoch ms

  const PrintAdminQuote({
    required this.reference,
    required this.fromProduct,
    required this.paper,
    required this.size,
    required this.customSize,
    required this.finish,
    required this.quantity,
    required this.firstName,
    required this.lastName,
    required this.company,
    required this.email,
    required this.phone,
    required this.notes,
    required this.createdAt,
  });

  factory PrintAdminQuote.fromMap(Map<String, dynamic> m) {
    // Defensive parsing (pack precedent): PostgREST shapes drift (created_at
    // as ISO-8601). Never let a malformed row throw a raw TypeError into the
    // UI — normalize here so callers only handle FormatException/DioException.
    int createdAtOf(Object? v) {
      if (v is num) return v.toInt();
      if (v is String) {
        final asNum = num.tryParse(v);
        if (asNum != null) return asNum.toInt();
        final asDate = DateTime.tryParse(v);
        if (asDate != null) return asDate.millisecondsSinceEpoch;
      }
      return 0;
    }

    String str(Object? v) => v?.toString() ?? '';
    return PrintAdminQuote(
      reference: str(m['reference']),
      fromProduct: str(m['from_product']),
      paper: str(m['paper']),
      size: str(m['size']),
      customSize: str(m['custom_size']),
      finish: str(m['finish']),
      quantity: str(m['quantity']),
      firstName: str(m['first_name']),
      lastName: str(m['last_name']),
      company: str(m['company']),
      email: str(m['email']),
      phone: str(m['phone']),
      notes: str(m['notes']),
      createdAt: createdAtOf(m['created_at']),
    );
  }

  String get fullName => '$firstName $lastName'.trim();
}

/// No usable admin session (signed out, expired, or non-admin): the UI
/// falls back to the login form. Identity is the Supabase user + the
/// `print_quotes_admin_select` RLS policy — no shared secret exists.
class PrintAdminUnauthorized implements Exception {
  const PrintAdminUnauthorized();
}

/// Reads incoming quotes straight from PostgREST (`print_quotes`) with the
/// admin's own user JWT. Row access is enforced server-side by the
/// `print_quotes_admin_select` RLS policy (print admins read their own
/// company's rows; everyone else reads nothing).
///
/// B2: the fetch skeleton (token gate -> GET -> bare-array check ->
/// 401/403 -> unauthorized -> FormatException normalize) is shared in
/// [AdminQuotesRepository]; this subclass pins the app's identity —
/// endpoint/columns/error prefix, the app's own unauthorized type, and the
/// app-local 14-field model (the pack twin parses a genuinely different
/// 17-field table contract).
class PrintAdminRepository extends AdminQuotesRepository<PrintAdminQuote> {
  /// Columns rendered by the admin console — exactly what [PrintAdminQuote]
  /// parses, nothing more.
  static const _columns =
      'reference,from_product,paper,size,custom_size,finish,quantity,'
      'first_name,last_name,company,email,phone,notes,created_at';

  /// PostgREST page bound — [AdminQuotesRepository] owns the fetch.
  static const defaultPageSize = AdminQuotesRepository.defaultPageSize;

  // (dio is app-defaulted and company is app-pinned in the explicit super
  // call — super parameters cannot combine with a superinitializer, and
  // the fail-closed default Dio must resolve at CONSTRUCTION time.)
  // ignore: use_super_parameters
  PrintAdminRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : super(
         company: CompanyConfig('print'),
         dio: dio,
         tokenProvider: tokenProvider,
       );

  @override
  String get endpoint => '/print_quotes';

  @override
  String get columns => _columns;

  @override
  String get errorContext => 'print-admin';

  @override
  Exception unauthorized() => const PrintAdminUnauthorized();

  @override
  PrintAdminQuote parseRow(Map<String, Object?> row) =>
      PrintAdminQuote.fromMap(row);
}
