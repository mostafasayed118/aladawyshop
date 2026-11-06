import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import '../security/secure_storage_service.dart';
import 'api_key_interceptor.dart';
import 'auth_interceptor.dart';
import 'company_config.dart';
import 'company_header_interceptor.dart';
import 'retry_interceptor.dart';
import 'supabase_auth_client.dart';

/// Builds the shared Dio client for Adawy apps.
///
/// Interceptor order (request path): api key → auth → company header → retry
/// → logging. Error path runs in reverse, so the logger records each failed
/// attempt before the retry interceptor re-fires.
///
/// [apiKey] is the Supabase publishable/anon key. Supabase rejects any request
/// without it (even an authenticated one), so it goes first and every
/// downstream interceptor sees a request the gateway will accept. Omit it for
/// non-Supabase backends.
///
/// Architectural rule: POST/push has NO dio-level retry  the sync outbox
/// state machine (sync-design.md §7) owns push retries with idempotency keys.
/// Two retry layers would multiply backoff waits instead of adding safety.
class DioFactory {
  static const connectTimeout = Duration(seconds: 15);
  static const receiveTimeout = Duration(seconds: 30);
  static const sendTimeout = Duration(seconds: 30);

  static Dio create({
    required CompanyConfig company,
    required SecureStorageService secureStorage,
    String? baseUrl,
    String? apiKey,
    // AUTH-CYCLE G2 (2026-10-08): the refresh client must wrap THIS dio (the
    // retried request re-runs the full chain  apikey/company headers must be
    // re-applied), and THIS dio does not exist until the factory runs  hence
    // a builder called inside create, not a pre-built client param. Null =
    // the interceptor's refresh path stays absent (401 behaves as before).
    SupabaseAuthClient? Function(Dio dio)? authClientBuilder,
    void Function()? onSessionDead,
    bool enableLogging = kDebugMode,
    Future<void> Function(Duration) retrySleeper = Future.delayed,
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl ?? '',
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
    final authClient = authClientBuilder?.call(dio);
    dio.interceptors.addAll([
      if (apiKey != null && apiKey.isNotEmpty) ApiKeyInterceptor(apiKey),
      AuthInterceptor(
        secureStorage,
        authClient: authClient,
        onSessionDead: onSessionDead,
      ),
      CompanyHeaderInterceptor(company),
      RetryInterceptor(dio, sleeper: retrySleeper),
      // Debug only. All body/header flags are pinned OFF explicitly
      // (pretty_dio_logger 1.4 defaults are already false for
      // requestHeader/requestBody, but the pin survives a future default
      // flip), so bearer tokens and session payloads never land in the
      // console. Param name is `requestHeader` (singular) in 1.4.
      if (enableLogging)
        PrettyDioLogger(
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
        ),
    ]);
    return dio;
  }
}
