// ignore_for_file: prefer_initializing_formals
// (same as pack_admin_auth: named params at the call-site, `_` fields).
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
class PrintAdminRepository {
  final Dio _dio;
  final Future<String?> Function() _tokenProvider;

  /// Default page size for [fetchQuotes] — PostgREST `limit`. Callers needing
  /// more use [fetchQuotesPage] with an explicit offset.
  static const defaultPageSize = 100;

  PrintAdminRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : _dio =
           dio ??
           _defaultDio(),
       _tokenProvider = tokenProvider;

  /// Explicit-arg composition (APP-CONFIG-MIGRATE M2): callers pass [dio]
  /// (injection/tests always do); a bare construction resolves the config
  /// fail-closed — StateError without the SUPABASE_URL / SUPABASE_ANON_KEY
  /// dart-defines, never an empty base URL.
  static Dio _defaultDio() {
    final config = SupabaseConfig.resolve();
    return DioFactory.create(
      company: CompanyConfig('print'),
      secureStorage: SecureStorageService(),
      baseUrl: '${config.url}/rest/v1',
      apiKey: config.anonKey,
    );
  }

  /// Columns rendered by the admin console — exactly what [PrintAdminQuote]
  /// parses, nothing more.
  static const _columns =
      'reference,from_product,paper,size,custom_size,finish,quantity,'
      'first_name,last_name,company,email,phone,notes,created_at';

  Future<List<PrintAdminQuote>> fetchQuotes({int limit = defaultPageSize}) =>
      fetchQuotesPage(limit: limit, offset: 0);

  /// Paged read — `limit`/`offset` map straight to PostgREST so the 100-row
  /// eager table can grow into infinite scroll without a new repository.
  Future<List<PrintAdminQuote>> fetchQuotesPage({
    int limit = defaultPageSize,
    int offset = 0,
  }) async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw const PrintAdminUnauthorized();
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        '/print_quotes',
        queryParameters: {
          'company_id': 'eq.print',
          'select': _columns,
          'order': 'created_at.desc',
          'limit': limit,
          if (offset > 0) 'offset': offset,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final raw = res.data;
      if (raw is! List) {
        throw const FormatException('print-admin: expected array');
      }
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw const PrintAdminUnauthorized();
      rethrow;
    }
    try {
      return [
        for (final row in list)
          PrintAdminQuote.fromMap((row as Map).cast<String, dynamic>()),
      ];
    } on FormatException {
      rethrow;
    } catch (e) {
      // Was an uncaught TypeError (crash DoS on a malformed row). Normalize
      // to FormatException so the UI shows one error state, never a crash.
      throw FormatException('print-admin: malformed row: $e');
    }
  }
}
