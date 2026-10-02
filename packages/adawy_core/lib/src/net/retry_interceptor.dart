import 'package:dio/dio.dart';

// ignore_for_file: prefer_initializing_formals — the public `sleeper` param
// feeds the private `_sleeper` field; `this._sleeper` would force every
// caller (incl. dio_factory) to pass the private name `_sleeper:`.

/// Retries idempotent GET (pull) requests only: 2s → 8s → 30s, max 3 retries,
/// on network errors + 5xx + 429.
///
/// POST/push is deliberately NOT retried here — push retries belong to the
/// sync outbox state machine (sync-design.md §7). A dio-level retry on top of
/// the outbox would multiply backoff waits instead of adding safety.
class RetryInterceptor extends Interceptor {
  static const maxRetries = 3;

  static const retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 8),
    Duration(seconds: 30),
  ];

  static const _attemptKey = 'adawy_retry_attempt';

  final Dio _dio;
  final Future<void> Function(Duration) _sleeper;

  /// [sleeper] is injectable so tests never wait out the real backoff.
  RetryInterceptor(
    this._dio, {
    Future<void> Function(Duration) sleeper = Future.delayed,
  }) : _sleeper = sleeper;

  /// Pure decision function — unit-testable without a Dio instance.
  static bool shouldRetry(DioException err) {
    if (err.requestOptions.method != 'GET') return false;
    final status = err.response?.statusCode;
    if (status == 429 || (status != null && status >= 500)) return true;
    return switch (err.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => true,
      _ => false,
    };
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final attempt = (err.requestOptions.extra[_attemptKey] as int?) ?? 0;
    if (attempt >= maxRetries || !shouldRetry(err)) {
      handler.next(err);
      return;
    }
    err.requestOptions.extra[_attemptKey] = attempt + 1;
    await _sleeper(retryDelays[attempt]);
    try {
      // Re-fetch through the full chain (auth re-reads the token, headers
      // re-applied). The bumped attempt counter stops infinite recursion.
      final response = await _dio.fetch<dynamic>(err.requestOptions);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
