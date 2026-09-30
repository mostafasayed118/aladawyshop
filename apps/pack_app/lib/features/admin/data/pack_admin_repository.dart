// ignore_for_file: prefer_initializing_formals
// (same as pack_admin_auth: named params at the call-site, `_` fields).
import 'package:dio/dio.dart';

import '../../../shared/config/supabase_config.dart';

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

  factory PackAdminQuote.fromMap(Map<String, dynamic> m) => PackAdminQuote(
        reference: m['reference'] as String? ?? '',
        product: m['product'] as String? ?? '',
        layers: m['layers'] as String? ?? '',
        shape: m['shape'] as String? ?? '',
        size: m['size'] as String? ?? '',
        material: m['material'] as String? ?? '',
        finish: m['finish'] as String? ?? '',
        extras: (m['extras'] as List? ?? const []).cast<String>(),
        quantity: m['quantity'] as String? ?? '',
        firstName: m['first_name'] as String? ?? '',
        lastName: m['last_name'] as String? ?? '',
        company: m['company'] as String? ?? '',
        country: m['country'] as String? ?? '',
        email: m['email'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        notes: m['notes'] as String? ?? '',
        createdAt: (m['created_at'] as num?)?.toInt() ?? 0,
      );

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

  PackAdminRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
    SupabaseConfig config = SupabaseConfig.fromEnvironment,
  })  : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${config.url}/rest/v1',
              headers: {'apikey': config.anonKey},
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
            )),
        _tokenProvider = tokenProvider;

  /// Columns rendered by the admin console — exactly what [PackAdminQuote]
  /// parses, nothing more (PII is already the point of this screen; no
  /// wider select).
  static const _columns = 'reference,product,layers,shape,size,material,'
      'finish,extras,quantity,first_name,last_name,company,country,'
      'email,phone,notes,created_at';

  Future<List<PackAdminQuote>> fetchQuotes() async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw const PackAdminUnauthorized();
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        '/pack_quotes',
        queryParameters: const {
          'company_id': 'eq.pack',
          'select': _columns,
          'order': 'created_at.desc',
          'limit': 100,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final raw = res.data;
      if (raw is! List) throw const FormatException('pack-admin: expected array');
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw const PackAdminUnauthorized();
      rethrow;
    }
    return [
      for (final row in list)
        PackAdminQuote.fromMap((row as Map).cast<String, dynamic>()),
    ];
  }
}
