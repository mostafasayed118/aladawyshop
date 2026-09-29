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

/// Wrong admin PIN (function answers 401).
class PackAdminUnauthorized implements Exception {
  const PackAdminUnauthorized();
}

/// Reads incoming quotes through the `pack-admin-quotes` Edge Function.
/// The PIN is supplied per call by the UI — it is never stored client-side;
/// verification happens server-side against the function's ADMIN_PIN secret.
class PackAdminRepository {
  final Dio _dio;

  PackAdminRepository({Dio? dio, SupabaseConfig config = SupabaseConfig.fromEnvironment})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${config.url}/functions/v1',
              headers: {'Authorization': 'Bearer ${config.anonKey}'},
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
            ));

  Future<List<PackAdminQuote>> fetchQuotes({required String pin}) async {
    final List<dynamic> list;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/pack-admin-quotes',
        options: Options(headers: {'X-Admin-Pin': pin}),
      );
      final raw = res.data?['quotes'];
      if (raw is! List) throw const FormatException('pack-admin: no quotes');
      list = raw;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) throw const PackAdminUnauthorized();
      rethrow;
    }
    return [
      for (final row in list)
        PackAdminQuote.fromMap((row as Map).cast<String, dynamic>()),
    ];
  }
}
