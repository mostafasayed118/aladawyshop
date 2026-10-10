import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

/// One incoming quote request, exactly as stored in `pack_quotes`.
class PackAdminQuote {
  final String reference;
  final String product;
  final String layers;
  final String shape;
  final String size;
  final String material;
  final String finish;
  final List<String> extras;
  final String quantity;
  final String firstName;
  final String lastName;
  final String company;
  final String country;
  final String email;
  final String phone;
  final String notes;
  final int createdAt; // epoch ms

  const PackAdminQuote({
    required this.reference,
    required this.product,
    required this.layers,
    required this.shape,
    required this.size,
    required this.material,
    required this.finish,
    required this.extras,
    required this.quantity,
    required this.firstName,
    required this.lastName,
    required this.company,
    required this.country,
    required this.email,
    required this.phone,
    required this.notes,
    required this.createdAt,
  });

  factory PackAdminQuote.fromMap(Map<String, dynamic> m) {
    // Defensive parsing: PostgREST shapes drift (extras as string, created_at
    // as ISO-8601). Never let a malformed row throw a raw TypeError into the
    // UI — normalize here so callers only handle FormatException/DioException.
    List<String> extrasOf(Object? v) {
      if (v == null) return const [];
      if (v is List) return v.map((e) => e.toString()).toList();
      if (v is String && v.isEmpty) return const [];
      if (v is String) return [v];
      return const [];
    }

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
    return PackAdminQuote(
      reference: str(m['reference']),
      product: str(m['product']),
      layers: str(m['layers']),
      shape: str(m['shape']),
      size: str(m['size']),
      material: str(m['material']),
      finish: str(m['finish']),
      extras: extrasOf(m['extras']),
      quantity: str(m['quantity']),
      firstName: str(m['first_name']),
      lastName: str(m['last_name']),
      company: str(m['company']),
      country: str(m['country']),
      email: str(m['email']),
      phone: str(m['phone']),
      notes: str(m['notes']),
      createdAt: createdAtOf(m['created_at']),
    );
  }

  String get fullName => '$firstName $lastName'.trim();
}

/// No usable admin session (signed out, expired, or non-admin): the UI
/// falls back to the login form. Task 5.7 replaced the PIN gate — there is
/// no shared secret anymore; identity is the Supabase user + RLS.
class PackAdminUnauthorized implements Exception {
  const PackAdminUnauthorized();
}

/// Reads incoming quotes straight from PostgREST (`pack_quotes`) with the
/// admin's own user JWT. Row access is enforced server-side by the
/// `pack_quotes_admin_select` RLS policy (admins read their own company's
/// rows; everyone else reads nothing) — the PIN Edge Function is retired.
///
/// B2: the fetch skeleton (token gate -> GET -> bare-array check ->
/// 401/403 -> unauthorized -> FormatException normalize) is shared in
/// [AdminQuotesRepository]; this subclass pins the app's identity —
/// endpoint/columns/error prefix, the app's own unauthorized type, and the
/// app-local 17-field model (the print twin parses a genuinely different
/// 12-field table contract).
class PackAdminRepository extends AdminQuotesRepository<PackAdminQuote> {
  /// Columns rendered by the admin console — exactly what [PackAdminQuote]
  /// parses, nothing more (PII is already the point of this screen; no
  /// wider select).
  static const _columns =
      'reference,product,layers,shape,size,material,'
      'finish,extras,quantity,first_name,last_name,company,country,'
      'email,phone,notes,created_at';

  /// PostgREST page bound — [AdminQuotesRepository] owns the fetch.
  static const defaultPageSize = AdminQuotesRepository.defaultPageSize;

  // (dio is app-defaulted and company is app-pinned in the explicit super
  // call — super parameters cannot combine with a superinitializer, and
  // the fail-closed default Dio must resolve at CONSTRUCTION time.)
  // ignore: use_super_parameters
  PackAdminRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : super(
         company: CompanyConfig('pack'),
         dio: dio,
         tokenProvider: tokenProvider,
       );

  @override
  String get endpoint => '/pack_quotes';

  @override
  String get columns => _columns;

  @override
  String get errorContext => 'pack-admin';

  @override
  Exception unauthorized() => const PackAdminUnauthorized();

  @override
  PackAdminQuote parseRow(Map<String, Object?> row) =>
      PackAdminQuote.fromMap(row);
}
