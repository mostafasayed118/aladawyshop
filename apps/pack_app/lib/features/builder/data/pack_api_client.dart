import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

/// Thin Dio wrapper around the `pack-quote` Supabase Edge Function
/// (`<SUPABASE_URL>/functions/v1/pack-quote`).
///
/// The gateway (verify_jwt) accepts the public anon key as the Bearer token;
/// payload validation and the `pack_quotes` insert happen server-side.
///
/// Auth is sent PER-REQUEST (`Authorization: Bearer <anon>`) so the client
/// works with any Dio — including the shared [DioFactory] instance from DI
/// (which carries apikey/company/retry interceptors). Previously this class
/// built a bare `Dio(BaseOptions(...))` with its own 10s/15s timeouts,
/// silently skipping every interceptor.
class PackApiClient {
  PackApiClient({
    Dio? dio,
    SupabaseConfig config = SupabaseConfig.fromEnvironment,
  }) : _dio =
           dio ??
           DioFactory.create(
             company: CompanyConfig('pack'),
             secureStorage: SecureStorageService(),
             baseUrl: '${config.url}/functions/v1',
             apiKey: config.anonKey,
           ),
       _config = config;

  final Dio _dio;
  final SupabaseConfig _config;

  /// POSTs the wizard payload (snake_case, as the function expects) and
  /// returns the generated reference (`PK-<year>-<seq>`).
  ///
  /// Throws on any transport/HTTP/validation failure — the repository maps
  /// every throw to [QuoteFailure].
  Future<String> submitQuote(Map<String, dynamic> payload) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pack-quote',
      data: payload,
      options: Options(headers: {'Authorization': 'Bearer ${_config.anonKey}'}),
    );
    final reference = res.data?['reference'];
    if (reference is String && reference.isNotEmpty) return reference;
    throw const FormatException('pack-quote: missing reference');
  }
}
