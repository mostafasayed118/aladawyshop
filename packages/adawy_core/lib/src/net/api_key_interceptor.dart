import 'package:dio/dio.dart';

/// Attaches Supabase's `apikey` header on every request.
///
/// PostgREST and GoTrue both reject a request that carries no `apikey`, even
/// one that is already authenticated with a user JWT. The value is the
/// publishable/anon key — it is not a secret, but it must be present.
///
/// The header is only set when absent so an explicit per-request override
/// still wins.
class ApiKeyInterceptor extends Interceptor {
  final String apiKey;

  ApiKeyInterceptor(this.apiKey);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (apiKey.isNotEmpty && !options.headers.containsKey('apikey')) {
      options.headers['apikey'] = apiKey;
    }
    handler.next(options);
  }
}
