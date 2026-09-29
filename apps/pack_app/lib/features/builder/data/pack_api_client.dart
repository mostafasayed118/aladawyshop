import 'package:dio/dio.dart';

import '../../../shared/config/supabase_config.dart';

/// Thin Dio wrapper around the `pack-quote` Supabase Edge Function
/// (`<SUPABASE_URL>/functions/v1/pack-quote`).
///
/// The gateway (verify_jwt) accepts the public anon key as the Bearer token;
/// payload validation and the `pack_quotes` insert happen server-side.
class PackApiClient {
  PackApiClient({Dio? dio, SupabaseConfig config = SupabaseConfig.fromEnvironment})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${config.url}/functions/v1',
              headers: {'Authorization': 'Bearer ${config.anonKey}'},
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
            ));

  final Dio _dio;

  /// POSTs the wizard payload (snake_case, as the function expects) and
  /// returns the generated reference (`PK-<year>-<seq>`).
  ///
  /// Throws on any transport/HTTP/validation failure — the repository maps
  /// every throw to [QuoteFailure].
  Future<String> submitQuote(Map<String, dynamic> payload) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pack-quote',
      data: payload,
    );
    final reference = res.data?['reference'];
    if (reference is String && reference.isNotEmpty) return reference;
    throw const FormatException('pack-quote: missing reference');
  }
}
