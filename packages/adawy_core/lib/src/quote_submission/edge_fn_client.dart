import 'package:dio/dio.dart';

import '../net/company_config.dart';
import '../net/dio_factory.dart';
import '../net/supabase_config.dart';
import '../security/secure_storage_service.dart';

/// Shared gateway for the Supabase Edge Functions
/// (`<SUPABASE_URL>/functions/v1/<path>`): POSTs a snake_case payload and
/// unwraps the generated reference from the JSON body. Hoisted here once it
/// gained its second consumer (pack quote/contact → print quote,
/// PRINT-BACKEND-SEAM) per governance §4.1.
///
/// The gateway (verify_jwt) accepts the public anon key as the Bearer token;
/// payload validation and the table insert happen server-side.
///
/// Auth is sent PER-REQUEST (`Authorization: Bearer <anon>`) so the client
/// works with any Dio — including the shared [DioFactory] instance from DI
/// (which carries apikey/company/retry interceptors).
class EdgeFnClient {
  /// [config] defaults to `SupabaseConfig.resolve()` — fail-closed
  /// (CORE-HARDEN C1): composing without the SUPABASE_URL /
  /// SUPABASE_ANON_KEY dart-defines throws a StateError instead of pointing
  /// at an empty host. Tests inject a config explicitly.
  factory EdgeFnClient(
    String path, {
    required CompanyConfig company,
    Dio? dio,
    SupabaseConfig? config,
  }) => EdgeFnClient._(
    path,
    company: company,
    dio: dio,
    config: config ?? SupabaseConfig.resolve(),
  );

  EdgeFnClient._(
    this.path, {
    required CompanyConfig company,
    Dio? dio,
    required SupabaseConfig config,
  }) : _dio =
           dio ??
           DioFactory.create(
             company: company,
             secureStorage: SecureStorageService(),
             baseUrl: '${config.url}/functions/v1',
             apiKey: config.anonKey,
           ),
       _config = config;

  /// Function route with the leading slash, e.g. `/pack-quote`.
  final String path;

  final Dio _dio;
  final SupabaseConfig _config;

  /// POSTs [payload] and returns [responseKey] from the 2xx JSON body.
  ///
  /// Throws on any transport/HTTP/validation failure (DioException) and with
  /// a [FormatException] when the body lacks a usable [responseKey] — the
  /// feature repositories map every throw to their own failure type.
  Future<String> submit(
    Map<String, dynamic> payload, {
    required String responseKey,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      path,
      data: payload,
      options: Options(headers: {'Authorization': 'Bearer ${_config.anonKey}'}),
    );
    final ref = res.data?[responseKey];
    if (ref is String && ref.isNotEmpty) return ref;
    throw FormatException('$path: missing $responseKey');
  }
}
