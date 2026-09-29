import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import '../security/secure_storage_service.dart';
import 'api_key_interceptor.dart';
import 'auth_interceptor.dart';
import 'company_config.dart';
import 'company_header_interceptor.dart';
import 'retry_interceptor.dart';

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
/// Architectural rule: POST/push has NO dio-level retry — the sync outbox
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
    dio.interceptors.addAll([
      if (apiKey != null && apiKey.isNotEmpty) ApiKeyInterceptor(apiKey),
      AuthInterceptor(secureStorage),
      CompanyHeaderInterceptor(company),
      RetryInterceptor(dio, sleeper: retrySleeper),
      // Debug only. PrettyDioLogger defaults keep request headers/bodies off,
      // so the bearer token never lands in the console.
      if (enableLogging) PrettyDioLogger(),
    ]);
    return dio;
  }
}
