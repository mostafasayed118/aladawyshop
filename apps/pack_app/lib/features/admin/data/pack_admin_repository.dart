// ignore_for_file: prefer_initializing_formals
// (same as pack_admin_auth: named params at the call-site, `_` fields).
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
class PackAdminRepository {
  final Dio _dio;
  final Future<String?> Function() _tokenProvider;

  /// Default page size for [fetchQuotes] — PostgREST `limit`. Callers needing
  /// more use [fetchQuotesPage] with an explicit offset.
  static const defaultPageSize = 100;

  PackAdminRepository({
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
      company: CompanyConfig('pack'),
      secureStorage: SecureStorageService(),
      baseUrl: '${config.url}/rest/v1',
      apiKey: config.anonKey,
    );
  }

  /// Columns rendered by the admin console — exactly what [PackAdminQuote]
  /// parses, nothing more (PII is already the point of this screen; no
  /// wider select).
  static const _columns =
      'reference,product,layers,shape,size,material,'
      'finish,extras,quantity,first_name,last_name,company,country,'
      'email,phone,notes,created_at';

  Future<List<PackAdminQuote>> fetchQuotes({int limit = defaultPageSize}) =>
      fetchQuotesPage(limit: limit, offset: 0);

  /// Paged read — `limit`/`offset` map straight to PostgREST so the 100-row
  /// eager table can grow into infinite scroll without a new repository.
  Future<List<PackAdminQuote>> fetchQuotesPage({
    int limit = defaultPageSize,
    int offset = 0,
  }) async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw const PackAdminUnauthorized();
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        '/pack_quotes',
        queryParameters: {
          'company_id': 'eq.pack',
          'select': _columns,
          'order': 'created_at.desc',
          'limit': limit,
          if (offset > 0) 'offset': offset,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final raw = res.data;
      if (raw is! List) {
        throw const FormatException('pack-admin: expected array');
      }
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw const PackAdminUnauthorized();
      rethrow;
    }
    try {
      return [
        for (final row in list)
          PackAdminQuote.fromMap((row as Map).cast<String, dynamic>()),
      ];
    } on FormatException {
      rethrow;
    } catch (e) {
      // Was an uncaught TypeError (crash DoS on a malformed row). Normalize
      // to FormatException so the UI shows one error state, never a crash.
      throw FormatException('pack-admin: malformed row: $e');
    }
  }
}
